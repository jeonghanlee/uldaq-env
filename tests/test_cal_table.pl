#!/usr/bin/env perl
# Test of the calibration table selection of a network E-TC, against an installed patched
# library.
#
# The library is the real one. Only the external E-TC endpoint is simulated by the fixture in
# tests/fixtures/ETC.pm, inside a network namespace that this script enters itself. The fixture
# keeps the measurement configuration byte that the library writes: bit 0 disables the open
# thermocouple detection and bit 1 selects the field calibration table.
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
use ETC;

use constant NAMESPACE_MARK => 'ULDAQ_CAL_TABLE_NAMESPACE';
use constant ADDRESS        => '192.0.2.2';
use constant PORT           => 54211;
use constant INTERFACE      => 'sim0';
use constant REPLY_BOUND_S  => 30;
use constant EXEC_FAILURE   => 127;

use constant ERR_NO_ERROR => 0;

# Values of the public header: calibration table types and open thermocouple detection modes.
use constant AI_CTT_FACTORY => 1;
use constant AI_CTT_FIELD   => 2;
use constant OTD_DISABLED   => 1;

# Measurement configuration byte of the E-TC.
use constant BIT_OTD_OFF => 0x01;
use constant BIT_FIELD   => 0x02;

my $USAGE = "Usage: test_cal_table.pl --prefix DIR --workspace DIR\n"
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
    my $binary = "$evidence/cal_table_client";
    my @command = (find_command('g++'), '-o', $binary, "$RealBin/cal_table_client.cpp",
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

# Returns the measurement configuration byte that the fixture holds.
sub device_byte {
    return ord($fixture->{measure});
}

sub scenario {
    my @fields;

    $fixture->{online} = 1;
    @fields = ask('descriptor ' . ADDRESS . ' ' . PORT . ' ' . INTERFACE);
    $fields[1] == ERR_NO_ERROR or fail_incomplete("the descriptor query failed with error $fields[1]");
    @fields = ask('create');
    $fields[1] == 0 or fail_incomplete('the device object was not created');
    @fields = ask('connect');
    $fields[1] == ERR_NO_ERROR or fail_incomplete("the connection failed with error $fields[1]");

    # The field table write starts from a byte without the field bit, so the bit read back shows
    # the write.
    device_byte() == 0 or fail_incomplete(sprintf('the fixture does not start with byte 00: %02x', device_byte()));
    @fields = ask('setcal ' . AI_CTT_FIELD);
    my $field_error = $fields[1];
    @fields = ask('getcal');
    check('field table write selects the field table', $field_error == ERR_NO_ERROR && $fields[1] == ERR_NO_ERROR && $fields[2] == AI_CTT_FIELD,
        "error=$field_error read_error=$fields[1] value=$fields[2] expected=" . AI_CTT_FIELD);

    # The factory table write starts from the byte with both bits set, placed in the fixture
    # directly, so the starting state does not depend on the function under test. Both bits must
    # read back as set before the write: a write that clears the wrong bit then changes the open
    # detection mode, and a write that clears no bit leaves the field table.
    $fixture->{measure} = chr(BIT_OTD_OFF | BIT_FIELD);
    @fields = ask('getcal');
    $fields[1] == ERR_NO_ERROR && $fields[2] == AI_CTT_FIELD
        or fail_incomplete("the field table is not read before the factory write: error=$fields[1] value=$fields[2]");
    @fields = ask('getotd');
    $fields[1] == ERR_NO_ERROR && $fields[2] == OTD_DISABLED
        or fail_incomplete("the open detection is not read as disabled before the factory write: error=$fields[1] value=$fields[2]");

    @fields = ask('setcal ' . AI_CTT_FACTORY);
    my $factory_error = $fields[1];
    my $byte = device_byte();
    @fields = ask('getcal');
    check('factory table write selects the factory table', $factory_error == ERR_NO_ERROR && $fields[1] == ERR_NO_ERROR && $fields[2] == AI_CTT_FACTORY,
        "error=$factory_error read_error=$fields[1] value=$fields[2] expected=" . AI_CTT_FACTORY);
    @fields = ask('getotd');
    check('factory table write keeps the open detection mode', $fields[1] == ERR_NO_ERROR && $fields[2] == OTD_DISABLED,
        "read_error=$fields[1] value=$fields[2] expected=" . OTD_DISABLED);
    check('factory table write leaves byte 01 in the device', $byte == BIT_OTD_OFF,
        sprintf('byte=%02x expected=%02x', $byte, BIT_OTD_OFF));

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
        print STDERR "test_cal_table: no installed library under $prefix\n";
        return 2;
    };
    $prefix = abs_path($prefix);
    $workspace = abs_path($workspace) // $workspace;
    if (!$ENV{+NAMESPACE_MARK}) {
        enter_namespace('--prefix', $prefix, '--workspace', $workspace);
    }
    -e $workspace and do {
        print STDERR "test_cal_table: workspace exists: $workspace\n";
        return 2;
    };
    mkdir($workspace) or do {
        print STDERR "test_cal_table: mkdir $workspace: $!\n";
        return 2;
    };
    $evidence = $workspace;

    my $verdict = 'Incomplete';
    my $status = 2;
    my $ok = eval {
        prepare_network();
        my $binary = build_client($prefix);
        record_library($prefix, $binary);
        $fixture = ETC->new(ADDRESS, PORT);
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
        print STDERR "test_cal_table: $error";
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
    print STDERR "test_cal_table: $error";
    $exit_status = 2;
};
exit $exit_status;
