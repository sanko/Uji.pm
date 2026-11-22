use v5.40;
use experimental 'class';
class Uji::Driver v0.0.1 {    # Base class and platform driver factory
    field $on_resize        : reader(_get_resize_handler)        = undef;
    field $on_close_request : reader(_get_close_request_handler) = undef;

    # Platform-neutral mapping. Adding a new OS is a table entry, not a new
    # branch in detect(). Unknown platforms fall back to the GTK4 driver.
    my %DRIVER_FOR
        = ( MSWin32 => 'Uji::Driver::Win32', darwin => 'Uji::Driver::Cocoa', linux => 'Uji::Driver::GTK4', freebsd => 'Uji::Driver::GTK4' );

    # Optional behaviours a driver may advertise. These are deliberately
    # behavioural: no backend, control class, or native flag appears here.
    # Drivers opt in; everything defaults to off so a stub is never mistaken
    # for a complete backend.
    my @CAPABILITIES = qw[
        windows
        native_menus
        context_menus
        native_dialogs
        modal_pump
        text_measure
        native_scrollbars
        canvas
        pointer_events
        virtual_rows
        cell_editing
        row_checkboxes
        column_reorder
        gridlines
        dark_mode
        dpi_scaling
        image
        status_bar
        tree_view
        toolbar
    ];

    sub driver_for ( $os = $^O ) {
        return $DRIVER_FOR{$os} // 'Uji::Driver::GTK4';
    }
    sub known_capabilities { return [@CAPABILITIES] }

    sub base_capabilities {
        return { map { $_ => 0 } @CAPABILITIES };
    }

    sub detect () {
        my $class = driver_for();
        my $file  = $class;
        $file =~ s{::}{/}g;
        require "$file.pm";
        return $class->new;
    }
    method capabilities () { return Uji::Driver::base_capabilities() }

    # Extra native chrome to add to a measured label when computing a control's
    # natural size. Drivers with heavier themes can override this; the defaults
    # keep portable layout arithmetic stable across backends.
    method control_chrome ($type) {
        return ( 24, 10, 26 ) if $type eq 'button';
        return ( 24, 4,  22 ) if $type eq 'checkbox'      || $type eq 'radio';
        return ( 34, 10, 0 )  if $type eq 'toggle_switch' || $type eq 'toggle_button';
        return ( 0,  0,  0 );
    }

    method supports ($capability) {
        return 0 unless defined $capability;
        return $self->capabilities->{$capability} ? 1 : 0;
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
    method set_resize_handler        ($cb) { $on_resize        = $cb; $self }
    method set_close_request_handler ($cb) { $on_close_request = $cb; $self }
};
1;

=pod

=encoding utf-8

=head1 NAME

Uji::Driver - platform driver interface and capability discovery

=head1 SYNOPSIS

    my $driver = Uji::Driver::detect();

    if ( $driver->supports('virtual_rows') ) {
        # rows can be supplied on demand via on_row
    }

    my $caps = $driver->capabilities;    # fresh hashref, safe to modify

=head1 Capabilities

A capability is a behavioural promise, not a native control or API name. All capabilities default to off; drivers opt
in by overriding C<capabilities>. C<supports> returns C<0> for unknown names, which keeps older callers working when
new capabilities are added.

=over

=item C<windows>

Multiple top-level windows.

=item C<native_menus>, C<context_menus>, C<native_dialogs>

Native menu bars, context menus, and system dialogs.

=item C<modal_pump>

The driver keeps subscriptions and repaints alive while a native modal loop is running.

=item C<text_measure>

The driver can measure text for layout via C<measure_text>.

=item C<native_scrollbars>

Native scrollbars on scrollable containers.

=item C<canvas>, C<pointer_events>

A drawable surface and pointer input translated to surface-local coordinates.

=item C<virtual_rows>

List-view rows can be supplied on demand via C<on_row>.

=item C<cell_editing>, C<row_checkboxes>, C<column_reorder>, C<gridlines>

Optional list-view behaviours.

=item C<dark_mode>

The driver can report a dark-mode preference via C<uses_dark_mode>. This does not imply automatic detection.

=item C<dpi_scaling>

The driver applies a display scale to layout and drawing.

=item C<tree_view>

The driver can realise hierarchical tree selection widgets with expansion and selection callbacks.

=item C<image>, C<status_bar>, C<toolbar>

Reserved capabilities for widgets that are not implemented yet. Drivers must not advertise them until the widget
exists.

=back

=head1 Implementing a driver

Override C<capabilities> and merge the result of C<Uji::Driver::base_capabilities()> with the behaviours the driver
actually implements:

    method capabilities () {
        return {
            %{ Uji::Driver::base_capabilities() },
            map { $_ => 1 } qw[canvas pointer_events text_measure],
        };
    }

Do not expose backend concepts in node descriptors. If a node needs a capability, query the driver; do not infer it
from a field such as C<ListView.virtual>.

=cut
