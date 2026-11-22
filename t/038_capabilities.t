use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Uji::Driver;
use Uji::Driver::Cocoa;
my @CAPS = @{ Uji::Driver::known_capabilities() };
subtest 'the base driver is conservative and returns fresh capability maps' => sub {
    my $driver = Uji::Driver->new;
    my $caps   = $driver->capabilities;
    is ref $caps,                      'HASH',         'capabilities returns a hashref';
    is [ sort keys %$caps ],           [ sort @CAPS ], 'every known capability is present';
    is [ grep { $caps->{$_} } @CAPS ], [],             'all capabilities default to off';
    for my $name ( @CAPS, 'not_a_capability' ) {
        is $driver->supports($name), 0, "supports($name) is false on the base driver";
    }
    is $driver->supports(undef), 0, 'an undefined capability name is false';
    my $copy = $driver->capabilities;
    $copy->{canvas} = 1;
    is $driver->supports('canvas'), 0, 'callers cannot mutate the driver capabilities';
};
subtest 'Cocoa remains a capability-only stub' => sub {
    my $driver = Uji::Driver::Cocoa->new;
    isa_ok $driver, ['Uji::Driver'], 'Uji::Driver::Cocoa inherits the base driver';
    is [ grep { $driver->supports($_) } @CAPS ], [], 'Cocoa advertises no capabilities yet';
};
subtest 'GTK4 opts into the implemented slice' => sub {
    skip_all 'GTK4 backend is Linux-only' unless $^O eq 'linux';
    my $loaded = eval { require Uji::Driver::GTK4; 1 };
    skip_all "GTK4 backend unavailable: $@" unless $loaded;
    my $driver = Uji::Driver::GTK4->new;
    isa_ok $driver, ['Uji::Driver'], 'Uji::Driver::GTK4 inherits the base driver';
    is [ sort grep { $driver->supports($_) } @CAPS ], [
        sort qw[
            windows text_measure canvas pointer_events context_menus native_menus
            native_dialogs native_scrollbars virtual_rows cell_editing
            row_checkboxes column_reorder gridlines tree_view
        ]
        ],
        'GTK4 advertises the implemented widget and container slice';
    is [ sort keys %{ $driver->capabilities } ], [ sort @CAPS ], 'GTK4 exposes the full capability map';
    my $copy = $driver->capabilities;
    $copy->{canvas} = 0;
    ok $driver->supports('canvas'), 'callers cannot mutate the driver capabilities';
};
subtest 'Win32 advertises what it implements and reserves the rest' => sub {
    skip_all 'Win32 only' unless $^O eq 'MSWin32';
    require Uji::Driver::Win32;
    my $driver      = Uji::Driver::Win32->new;
    my @implemented = qw[
        windows native_menus context_menus native_dialogs modal_pump
        text_measure native_scrollbars canvas pointer_events
        virtual_rows cell_editing row_checkboxes column_reorder gridlines
        dark_mode dpi_scaling tree_view
    ];
    my @reserved = qw[image status_bar toolbar];

    for my $name (@implemented) {
        ok $driver->supports($name), "Win32 supports $name";
    }
    for my $name (@reserved) {
        ok !$driver->supports($name), "Win32 leaves $name off until the widget exists";
    }
    is [ sort keys %{ $driver->capabilities } ], [ sort @CAPS ], 'Win32 exposes the full capability map';
};
done_testing;
