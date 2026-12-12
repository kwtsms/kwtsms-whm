package Cpanel::iContact::Provider;

# Test stub of the cPanel base class: same constructor shape as the real one.
use strict;
use warnings;

sub new {
    my ( $class, %over ) = @_;
    my $text = "Disk usage is high on /home\nUsed: 91%";
    return bless {
        contact => { %{ $over{contact} || {} } },
        args    => {
            subject   => '[host.example.com] Disk warning',
            text_body => \$text,
            to        => ['96500000001'],
            %{ $over{args} || {} },
        },
    }, $class;
}

1;
