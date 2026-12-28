use strict;
use warnings;
use File::Find;
use autodie;

my $prefix = "$ARGV[0]/";
chdir $ARGV[0];
# Use the remaining hash suffix to distinguish packages with the same name.
# Keep the byte length unchanged even in shebangs, ELF and Mach-O strings.
my $skip = length($prefix) - length('/nix/store/');
my $remain = 32 - $skip;
my $pattern = qr{/nix/store/[a-z0-9]{$skip}(?=[a-z0-9]{$remain}-)};
for my $name (glob '*') {
    next if $name eq 'root';
    my $short = substr($name, $skip);
    die "Path collision: $short" if -e $short || -l $short;
    rename $name, $short;
}

find({ no_chdir => 1, wanted => sub {
    my $path = $_;
    if (-l $path) {
        my $target = readlink $path;
        if ($target =~ s{^$pattern}{$prefix}) {
            unlink $path;
            symlink $target, $path;
        }
        return;
    }
    return unless -f $path && -s _;
    open my $fh, '+<', $path;
    local $/;
    my $data = <$fh>;
    return unless $data =~ s{$pattern}{$prefix}g;
    seek $fh, 0, 0;
    print $fh $data or die "$path: $!";
    close $fh;
    # arm64 little-endian MH_MAGIC_64. Rewriting load commands breaks signatures.
    if ($^O eq 'darwin' && substr($data, 0, 4) eq "\xcf\xfa\xed\xfe") {
        system('/usr/bin/codesign', '-f', '-s', '-', $path) == 0
            or die "Cannot sign $path";
    }
}}, '.');
