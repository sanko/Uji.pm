use v5.40;
use experimental 'class';
class Uji::Driver v0.0.1 {    # Base class and platform driver factory
    field $on_resize : reader(_get_resize_handler) = undef;

    # Platform-neutral mapping. Adding a new OS is a table entry, not a new
    # branch in detect(). Unknown platforms fall back to the GTK4 driver.
    my %DRIVER_FOR = (
        MSWin32 => 'Uji::Driver::Win32',
        darwin  => 'Uji::Driver::Cocoa',
        linux   => 'Uji::Driver::GTK4',
        freebsd => 'Uji::Driver::GTK4',
    );

    sub driver_for ($os = $^O) {
        return $DRIVER_FOR{$os} // 'Uji::Driver::GTK4';
    }

    sub detect () {
        my $class = driver_for();
        my $file  = $class;
        $file =~ s{::}{/}g;
        require "$file.pm";
        return $class->new;
    }

    method init ($channel) {...}
    method poll_events ()  {...}
    method mount              ($vtree)                            {...}
    method mount_children     ($vtree)                            {...}
    method mount_widget       ( $vnode, $parent_node_id = undef ) {...}
    method set_prop           ( $id, $prop, $val )                {...}
    method move_widget        ( $id, $x, $y, $w, $h )             {...}
    method destroy_widget     ($id)                               {...}
    method update_registry    ($node)                             {...}
    method sync_window_bounds ($vtree)                            {...}
    method set_resize_handler ($cb)                               { $on_resize = $cb; $self }
};
1;
