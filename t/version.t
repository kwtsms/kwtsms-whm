use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use Test::More;

# One version everywhere it appears.
require Cpanel::iContact::Provider::KwtSMS;
require Cpanel::iContact::Provider::Schema::KwtSMS;
my $v = $Cpanel::iContact::Provider::KwtSMS::VERSION;
like( $v, qr/^\d+\.\d+\.\d+$/, 'provider version looks like x.y.z' );
is( $Cpanel::iContact::Provider::Schema::KwtSMS::VERSION, $v, 'schema version matches' );

sub slurp {
    my ($f) = @_;
    open my $fh, '<', "$FindBin::Bin/../$f" or die "$f: $!";
    local $/;
    return <$fh>;
}
like( slurp('kwtsms-whm-get.sh'), qr/^VERSION="\Q$v\E"$/m, 'installer script version matches' );
like( slurp('README.md'),         qr{releases/download|/v\Q$v\E/kwtsms-whm-get\.sh}, 'README one-line install names this version' );
like( slurp('README.md'),         qr{kwtsms-whm-\Q$v\E\.tar\.gz}, 'README names this tarball' );
like( slurp('CHANGELOG.md'),      qr/^## \[\Q$v\E\]/m, 'CHANGELOG has this version' );

# The one-line install command is documented as download, then run.
like( slurp('README.md'), qr{curl -fsSL \S+/v\Q$v\E/kwtsms-whm-get\.sh -o kwtsms-whm-get\.sh && bash kwtsms-whm-get\.sh}, 'README install line' );

# Banned characters never appear in shipped files.
for my $f (qw(README.md CHANGELOG.md install.sh uninstall.sh kwtsms-whm-get.sh bin/kwtsms-whm-test
              lib/Cpanel/iContact/Provider/KwtSMS.pm lib/Cpanel/iContact/Provider/Schema/KwtSMS.pm)) {
    my $t = slurp($f);
    require Encode;
    $t = Encode::decode( 'UTF-8', $t );
    unlike( $t, qr/[\x{2013}\x{2014}\x{2018}\x{2019}\x{201C}\x{201D}\x{2026}]/, "$f has no dash, smart quote or ellipsis character" );
}

done_testing;
