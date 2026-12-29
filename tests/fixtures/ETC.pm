package ETC;
use strict;
use warnings;

use parent 'TC32';
use Socket qw(inet_aton);

my $CHANNELS = 8;
my $ALARM_CONFIG_LENGTH = 72;

# The E-TC shares discovery and command framing with the other Ethernet devices. The product identifier,
# the 8-channel temperature commands, the single measurement byte and the single pair of calibration dates
# differ; the inherited transport and fault injection stay external.
sub new {
    my ($class, @arguments) = @_;
    my $self = TC32::new($class, @arguments);
    $self->{types} = chr(1) x $CHANNELS;
    $self->{measure} = "\0";
    $self->{mode} = "\0";
    $self->{digital_in} = 1;
    $self->{output} = 0;
    $self->{direction} = 255;
    $self->{factory_date} = [23, 1, 2, 3, 4, 5];
    $self->{field_date} = [24, 3, 4, 5, 6, 7];
    return $self;
}

sub discovery {
    my ($self) = @_;
    my $mac = $self->{mac} // "\x02\0\0\0\0\x38";
    return 'D' . pack('a6vva16vvvva4vCa22', $mac, 0x138,
        0x100, 'E-TC-TEST       ', $self->{port}, $self->{port} + 1, 0, 0,
        inet_aton($self->{address}), 0x100, 0, "\0" x 22);
}

sub response {
    my ($self, $command, $data) = @_;
    if ($command == 0x10) {
        return $self->reject('invalid temperature request length') unless length($data) == 3;
        my ($mask, $units, $wait) = unpack('CCC', $data);
        return $self->reject('unexpected temperature units') if $units;
        return $self->reject('unexpected wait for new data') if $wait;
        return join('', map { pack('f<', $self->channel_value($_)) } grep { $mask & (1 << $_) } 0 .. $CHANNELS - 1);
    }
    return $self->read_only($command, $data, pack(q(f<f<), $self->cold_junction_value(0), $self->cold_junction_value(1)))
        if $command == 0x11;
    return $self->read_only($command, $data, $self->{types}) if $command == 0x12;
    if ($command == 0x13) {
        return $self->reject('invalid TC configuration length') unless length($data) == $CHANNELS;
        $self->{types} = $data;
        return '';
    }
    return $self->read_only($command, $data, $self->{measure}) if $command == 0x16;
    if ($command == 0x17) {
        return $self->reject('invalid measurement configuration length') unless length($data) == 1;
        $self->{measure} = $data;
        return '';
    }
    return $self->read_only($command, $data, $self->{mode}) if $command == 0x18;
    if ($command == 0x19) {
        return $self->reject('invalid measurement mode length') unless length($data) == 1;
        $self->{mode} = $data;
        return '';
    }
    return $self->read_only($command, $data, pack('C6', @{$self->{factory_date}})) if $command == 0x1e;
    return $self->read_only($command, $data, pack('C6', @{$self->{field_date}})) if $command == 0x20;
    return $self->read_only($command, $data, "\0" x $ALARM_CONFIG_LENGTH) if $command == 0x28;
    if ($command == 0x2b) {
        return $self->reject('invalid alarm status length') unless length($data) == 1;
        return '';
    }
    if ($command == 0x03 || $command == 0x05) {
        return $self->reject('invalid digital write length') unless length($data) == 1;
        $self->{$command == 0x03 ? 'output' : 'direction'} = ord($data);
        return '';
    }
    return $self->read_only($command, $data, pack('C', $self->{digital_in})) if $command == 0x00;
    return $self->read_only($command, $data, pack('C', $self->{output})) if $command == 0x02;
    return $self->read_only($command, $data, pack('C', $self->{direction})) if $command == 0x04;
    return $self->read_only($command, $data, pack('V', 0)) if $command == 0x30;
    return '' if $command == 0x31;
    return $self->reject(sprintf('unknown E-TC TCP command 0x%02x', $command));
}

# Returns the answer of a read command, or records an error for a request that carries parameters.
sub read_only {
    my ($self, $command, $data, $answer) = @_;
    return $answer unless length($data);
    return $self->reject(sprintf(q(unexpected parameters for command 0x%02x), $command));
}

1;

__END__

=head1 NAME

ETC - External E-TC UDP/TCP fixture for the temperature integration tests

=head1 DESCRIPTION

Uses the nonblocking Ethernet transport and fault injection of TC32 with the discovery reply and the command payloads of the E-TC (product identifier 0x138) as ULDAQ 1.2.2 sends them. The unit has 8 thermocouple channels. The temperature command 0x10 takes a channel mask, a unit and a wait flag as three bytes and answers one little-endian float for each requested channel; the temperature value of a channel is the C<temperature> key unless a per-channel value overrides it, with the same C<set_open>, C<set_disabled> and C<clear_channel_values> helpers as TC32. The command 0x11 answers the two cold-junction floats. The commands 0x12 and 0x13 read and write the 8 thermocouple types, where type 0 is a disabled channel; the commands 0x16 and 0x17 read and write the single measurement byte, whose bit 0 disables open detection and bit 1 selects the field calibration table, for the whole unit; the commands 0x18 and 0x19 read and write the measurement mode. The commands 0x1E and 0x20 answer the factory and field calibration dates, six bytes each. The commands 0x28 and 0x2B serve the alarm configuration and status, and the commands 0x00 to 0x05 and 0x30 and 0x31 the digital port and the counter, with the payloads of the E-1608. A request whose parameters differ from what ULDAQ sends, and every other command, is recorded as an error and closes the connection. The status commands 0x52 and 0x53 of the TC-32 are not answered, because ULDAQ does not send them to an E-TC at connection time. A fault selected for the command 0x10 applies to the next temperature request, whichever channel it reads.

=cut
