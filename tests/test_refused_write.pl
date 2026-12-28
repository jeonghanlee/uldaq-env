#!/usr/bin/env perl
# Test of a thermocouple configuration write that a network TC32 refuses, against an installed
# patched library.
#
# The library is the real one. Only the external TC32 endpoint is simulated by the fixture in
# tests/fixtures/TC32.pm, inside a network namespace that this script enters itself. A refusal
# is the fixture's status fault: a complete reply with a non-zero frame status and no payload.
#
# Exit status: 0 all checks passed, 1 a check failed, 2 usage error or an environment or
# collection error that leaves the verdict incomplete.
use strict;
use warnings;

use Cwd qw(abs_path);
use Digest::SHA;
use FindBin qw($RealBin);
use Getopt::Long qw(GetOptions);
use IO::Select;
use POSIX qw(:sys_wait_h);
use Time::HiRes qw(clock_gettime CLOCK_MONOTONIC);

use lib "$RealBin/fixtures";
use TC32;

use constant NAMESPACE_MARK => 'ULDAQ_REFUSED_WRITE_NAMESPACE';
use constant ADDRESS        => '192.0.2.2';
use constant PORT           => 54211;
use constant INTERFACE      => 'sim0';
use constant REPLY_BOUND_S  => 30;
use constant EXEC_FAILURE   => 127;

use constant CMD_TIN_CONFIG_W  => 0x15;
use constant ERR_NO_ERROR      => 0;
use constant ERR_DEV_NOT_READY => 86;

# Values of the public header: thermocouple types and channel types.
use constant TC_J        => 1;
use constant TC_K        => 2;
use constant TC_E        => 4;
use constant TC_N        => 8;
use constant AI_TC       => 2;
use constant AI_DISABLED => 1 << 30;

# Frame status values of a refusal. STATUS_BUSY is the value a real TC32 sent for a write that it
# did not store; STATUS_OTHER is a second non-zero value.
use constant STATUS_BUSY  => 3;
use constant STATUS_OTHER => 2;

use constant TC_CHANNEL   => 5;
use constant TYPE_CHANNEL => 6;

my $USAGE = "Usage: test_refused_write.pl --prefix DIR --workspace DIR\n"
    . "  --prefix DIR     installation prefix of the patched library (include and lib)\n"
    . "  --workspace DIR  new directory for the client binary and the evidence\n";

my @results;
my $fixture;
my $client_pid;
my ($client_in, $client_out);
my $client_buffer = '';
my $evidence = '';

sub now { return clock_gettime(CLOCK_MONOTONIC); }

sub fail_incomplete {
    my ($message) = @_;
    die "incomplete: $message\n";
}

sub find_command {
    my ($name) = @_;
    for my $dir (split(/:/, ($ENV{PATH} // '')), '/usr/sbin', '/sbin') {
        my $path = "$dir/$name";
        return $path if -x $path && !-d $path;
    }
    fail_incomplete("command not found: $name");
}

# Replaces the process with the command without a shell; a command that cannot be executed ends
# the child with EXEC_FAILURE.
sub exec_or_exit {
    my (@command) = @_;
    {
        no warnings 'exec';
        exec { $command[0] } @command;
    }
    POSIX::_exit(EXEC_FAILURE);
}

# Runs a command without a shell and returns when it exits with status 0.
sub run_command {
    my (@command) = @_;
    my $pid = fork();
    defined $pid or fail_incomplete("fork: $!");
    exec_or_exit(@command) if !$pid;
    waitpid($pid, 0) == $pid or fail_incomplete("waitpid: $!");
    my $status = $?;
    if ($status != 0) {
        my $how = ($status & 127) ? 'signal ' . ($status & 127) : 'status ' . ($status >> 8);
        fail_incomplete("command failed with $how: @command");
    }
    return;
}

sub append_evidence {
    my ($name, $content) = @_;
    my $path = "$evidence/$name";
    open(my $handle, '>>', $path) or fail_incomplete("open $path: $!");
    print {$handle} $content or fail_incomplete("write $path: $!");
    close($handle) or fail_incomplete("close $path: $!");
    return;
}

sub enter_namespace {
    my (@args) = @_;
    exec { 'unshare' } 'unshare', '-Urn', '/usr/bin/env', NAMESPACE_MARK . '=1', $^X, abs_path($0), @args
        or fail_incomplete("cannot enter a network namespace with unshare -Urn: $!");
}

sub prepare_network {
    my $ip = find_command('ip');
    run_command($ip, 'link', 'set', 'lo', 'up');
    run_command($ip, 'link', 'add', INTERFACE, 'type', 'dummy');
    run_command($ip, 'addr', 'add', '192.0.2.1/24', 'dev', INTERFACE);
    run_command($ip, 'link', 'set', INTERFACE, 'up');
    run_command($ip, 'addr', 'add', ADDRESS . '/32', 'dev', 'lo');
    return;
}

sub build_client {
    my ($prefix) = @_;
    my $binary = "$evidence/refused_write_client";
    my @command = (find_command('g++'), '-o', $binary, "$RealBin/refused_write_client.cpp",
        "-I$prefix/include", "-L$prefix/lib", "-Wl,-rpath,$prefix/lib", '-luldaq');
    append_evidence('commands.txt', "@command\n");
    run_command(@command);
    return $binary;
}

sub start_client {
    my ($binary) = @_;
    pipe(my $in_read, my $in_write) or fail_incomplete("pipe: $!");
    pipe(my $out_read, my $out_write) or fail_incomplete("pipe: $!");
    my $pid = fork();
    defined $pid or fail_incomplete("fork: $!");
    if (!$pid) {
        close($in_write);
        close($out_read);
        open(STDIN, '<&', $in_read) or POSIX::_exit(126);
        open(STDOUT, '>&', $out_write) or POSIX::_exit(126);
        exec_or_exit($binary);
    }
    close($in_read);
    close($out_write);
    $client_pid = $pid;
    $client_in = $in_write;
    $client_out = $out_read;
    return;
}

# Sends one command to the client and serves the fixture until the one-line reply arrives.
sub ask {
    my ($line) = @_;
    my $written = syswrite($client_in, "$line\n");
    defined $written && $written == length($line) + 1 or fail_incomplete("write to the client: $!");
    my $selector = IO::Select->new($client_out);
    my $limit = now() + REPLY_BOUND_S;
    while (1) {
        $fixture->poll(0.005);
        if ($selector->can_read(0)) {
            my $count = sysread($client_out, my $data, 4096);
            defined $count or fail_incomplete("read from the client: $!");
            $count or fail_incomplete("the client ended while answering: $line");
            $client_buffer .= $data;
        }
        if ($client_buffer =~ s/\A([^\n]*)\n//) {
            my $reply = $1;
            append_evidence('client.txt', "> $line\n< $reply\n");
            my @fields = split(/ /, $reply);
            my ($name) = split(/ /, $line);
            ($fields[0] // '') eq $name or fail_incomplete("unexpected reply '$reply' to '$line'");
            return @fields;
        }
        now() < $limit or fail_incomplete("no reply to '$line' within " . REPLY_BOUND_S . " s");
    }
}

sub check {
    my ($name, $condition, $detail) = @_;
    my $ok = $condition ? 1 : 0;
    push @results, [$name, $ok, $detail];
    printf "[%s] %s (%s)\n", $ok ? 'PASS' : 'FAIL', $name, $detail;
    append_evidence('checks.tsv', join("\t", $ok ? 'PASS' : 'FAIL', $name, $detail) . "\n");
    return;
}

sub record_library {
    my ($prefix, $binary) = @_;
    my $library = abs_path("$prefix/lib/libuldaq.so");
    defined $library or fail_incomplete("no library at $prefix/lib/libuldaq.so");
    my $digest = Digest::SHA->new(256);
    $digest->addfile($library);
    append_evidence('library.txt', "library=$library\nsha256=" . $digest->hexdigest . "\nclient=$binary\n");
    return;
}

# Sends a write that the device accepts and returns the error of the write and the value read
# back. The write and the read must both reach the device with frame status 0.
sub accepted_write {
    my ($set, $get, $channel, $value) = @_;
    my $faults_before = scalar @{$fixture->{faults}};
    my @written = ask("$set $channel $value");
    my @read = ask("$get $channel");
    scalar(@{$fixture->{faults}}) == $faults_before or fail_incomplete("a fault was applied to an accepted $set");
    $read[1] == ERR_NO_ERROR or fail_incomplete("$get $channel failed with error $read[1]");
    return ($written[1], $read[2]);
}

# Arms the status fault for the next type table write, sends the write and returns its error.
# The verdict of the case depends on the refusal having reached the client, so the reply frame
# that the fixture sent is read and recorded first; without it the run is incomplete.
sub refused_write {
    my ($set, $channel, $value, $status) = @_;
    my $faults_before = scalar @{$fixture->{faults}};
    my $traffic_before = scalar @{$fixture->{traffic}};
    $fixture->{fault} = [CMD_TIN_CONFIG_W, 'status', 0, $status];
    my @written = ask("$set $channel $value");
    my @faults = @{$fixture->{faults}}[$faults_before .. $#{$fixture->{faults}}];
    my @refused = grep { ($_->{fault} // '') eq 'status' } @{$fixture->{traffic}}[$traffic_before .. $#{$fixture->{traffic}}];
    my $expected = sprintf('db%02x%02x%02x0000', CMD_TIN_CONFIG_W | 0x80, @refused ? $refused[0]{frame} : 0, $status);
    my $reply = @refused ? ($refused[0]{reply} // '') : '';
    append_evidence('exposure.tsv', join("\t", "$set $channel $value", "status=$status", 'faults=' . scalar(@faults), "reply=$reply") . "\n");
    scalar(@faults) == 1 && scalar(@refused) == 1 && substr($reply, 0, length($expected)) eq $expected
        or fail_incomplete("the status $status refusal of '$set $channel $value' did not reach the client: reply '$reply'");
    defined $fixture->{fault} and fail_incomplete('the status fault stayed armed');
    return $written[1];
}

sub scenario {
    my @fields;
    my ($error, $value);

    $fixture->{online} = 1;
    @fields = ask('descriptor ' . ADDRESS . ' ' . PORT . ' ' . INTERFACE);
    $fields[1] == ERR_NO_ERROR or fail_incomplete("the descriptor query failed with error $fields[1]");
    @fields = ask('create');
    $fields[1] == 0 or fail_incomplete('the device object was not created');
    @fields = ask('connect');
    $fields[1] == ERR_NO_ERROR or fail_incomplete("the connection failed with error $fields[1]");

    # Every written value differs from the value the channel holds, so a read of the new value
    # shows the write and not the earlier state.
    @fields = ask('gettc ' . TC_CHANNEL);
    $fields[1] == ERR_NO_ERROR && $fields[2] == TC_J
        or fail_incomplete("channel " . TC_CHANNEL . " does not start as type J: error=$fields[1] value=$fields[2]");

    ($error, $value) = accepted_write('settc', 'gettc', TC_CHANNEL, TC_K);
    check('accepted thermocouple type write', $error == ERR_NO_ERROR && $value == TC_K,
        "error=$error value=$value expected=" . TC_K);

    $error = refused_write('settc', TC_CHANNEL, TC_N, STATUS_BUSY);
    check('refused thermocouple type write returns ERR_DEV_NOT_READY', $error == ERR_DEV_NOT_READY,
        "error=$error expected=" . ERR_DEV_NOT_READY);

    ($error, $value) = accepted_write('settc', 'gettc', TC_CHANNEL, TC_E);
    check('write after a refusal is accepted', $error == ERR_NO_ERROR && $value == TC_E,
        "error=$error value=$value expected=" . TC_E);

    ($error, $value) = accepted_write('setchan', 'getchan', TYPE_CHANNEL, AI_DISABLED);
    check('accepted channel type write', $error == ERR_NO_ERROR && $value == AI_DISABLED,
        "error=$error value=$value expected=" . AI_DISABLED);

    $error = refused_write('setchan', TYPE_CHANNEL, AI_TC, STATUS_BUSY);
    check('refused channel type write returns ERR_DEV_NOT_READY', $error == ERR_DEV_NOT_READY,
        "error=$error expected=" . ERR_DEV_NOT_READY);

    $error = refused_write('settc', TC_CHANNEL, TC_N, STATUS_OTHER);
    check('second status value returns ERR_DEV_NOT_READY', $error == ERR_DEV_NOT_READY,
        "error=$error expected=" . ERR_DEV_NOT_READY);

    ask('disconnect');
    ask('release');
    scalar(@{$fixture->{errors}}) == 0
        or fail_incomplete('the fixture recorded an unsupported request: ' . join('; ', @{$fixture->{errors}}));
    return;
}

sub stop_client {
    return unless $client_pid;
    syswrite($client_in, "quit\n");
    close($client_in);
    my $limit = now() + 5;
    while (now() < $limit) {
        my $done = waitpid($client_pid, WNOHANG);
        if ($done == $client_pid) { $client_pid = undef; return; }
        select(undef, undef, undef, 0.05);
    }
    kill 'KILL', $client_pid;
    waitpid($client_pid, 0);
    $client_pid = undef;
    return;
}

sub main {
    my (@args) = @_;
    my ($prefix, $workspace, $help);
    GetOptions('prefix=s' => \$prefix, 'workspace=s' => \$workspace, 'help' => \$help) or do {
        print STDERR $USAGE;
        return 2;
    };
    if ($help) { print $USAGE; return 0; }
    if (!defined $prefix || !defined $workspace || @ARGV) {
        print STDERR $USAGE;
        return 2;
    }
    -d "$prefix/lib" && -f "$prefix/include/uldaq.h" or do {
        print STDERR "test_refused_write: no installed library under $prefix\n";
        return 2;
    };
    $prefix = abs_path($prefix);
    $workspace = abs_path($workspace) // $workspace;
    if (!$ENV{+NAMESPACE_MARK}) {
        enter_namespace('--prefix', $prefix, '--workspace', $workspace);
    }
    -e $workspace and do {
        print STDERR "test_refused_write: workspace exists: $workspace\n";
        return 2;
    };
    mkdir($workspace) or do {
        print STDERR "test_refused_write: mkdir $workspace: $!\n";
        return 2;
    };
    $evidence = $workspace;

    my $verdict = 'Incomplete';
    my $status = 2;
    my $ok = eval {
        prepare_network();
        my $binary = build_client($prefix);
        record_library($prefix, $binary);
        $fixture = TC32->new(ADDRESS, PORT, {mac => "\x02\0\0\0\0\x32"});
        start_client($binary);
        scenario();
        1;
    };
    my $error = $ok ? '' : $@;
    stop_client();
    $fixture->close() if $fixture;
    my $failed = scalar(grep { !$_->[1] } @results);
    if ($ok) {
        $status = $failed ? 1 : 0;
        $verdict = $failed ? 'Failed' : 'Passed';
    } else {
        print STDERR "test_refused_write: $error";
    }
    printf "%s: %d checks, %d failed; evidence %s\n", $verdict, scalar(@results), $failed, $workspace;
    append_evidence('result.txt', "verdict=$verdict\nchecks=" . scalar(@results) . "\nfailed=$failed\nerror=$error");
    return $status;
}

my $exit_status;
eval {
    $exit_status = main(@ARGV);
    defined $exit_status or die "internal error: main returned no exit status\n";
    1;
} or do {
    my $error = $@;
    print STDERR "test_refused_write: $error";
    $exit_status = 2;
};
exit $exit_status;
