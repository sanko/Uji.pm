use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Uji;
use Uji::Layout;
use Uji::Driver;
skip_all 'GTK4 backend requires Linux runtime libraries' unless $^O eq 'linux';
my $AVAILABLE = eval {
    require Uji::Driver::GTK4;
    1;
};
skip_all "GTK4 backend unavailable: $@" unless $AVAILABLE;
use Acme::Parataxis::Channel;
my $channel = Acme::Parataxis::Channel->new( capacity => 1024 );
my $driver  = Uji::Driver::GTK4->new;
my $READY   = eval { $driver->init($channel); 1 };
skip_all "GTK4 display unavailable: $@" unless $READY;

sub drain_messages {
    my @messages;
    push @messages, $channel->get while $channel->size;
    return @messages;
}

sub pump_events ( $count = 8 ) {
    for ( 1 .. $count ) {
        $driver->poll_events;
        select undef, undef, undef, 0.02;
    }
    drain_messages();
}
my $view = Uji::window(
    id    => 'cmw',
    title => 'Context menu test',
    w     => 560,
    h     => 380,
    child => Uji::column(
        padding  => 12,
        spacing  => 8,
        children => [
            Uji::list_view(
                id           => 'cm-list',
                columns      => [ { label => 'SKU', width => 90 }, { label => 'Fruit', width => 140 } ],
                rows         => [ [ 'AP-01', 'Apples' ],           [ 'BA-02', 'Bananas' ] ],
                flex         => 1,
                context_menu => sub ($target) {
                    my $fruit = $target ? $target->{fruit} : 'none';
                    return [
                        { label     => "Restock $fruit", on_click => { type => 'RESTOCK', fruit => $fruit } },
                        { separator => 1 },
                        { label     => 'Help', enabled => 0 }
                    ];
                }
            ),
            Uji::button(
                id           => 'cm-button',
                label        => 'Right-click me',
                context_menu => [ { label => 'Quick Action', on_click => { type => 'QUICK' } } ]
            )
        ]
    )
);
my $layout = Uji::Layout->new( driver => $driver );
$driver->mount($view);
$layout->compute($view);
$driver->mount_children($view);
$layout->compute($view);
pump_events();
subtest 'GTK4 advertises context menus' => sub {
    ok $driver->supports('context_menus'), 'context_menus capability is enabled';
};
subtest 'list_view mounts as a visible native widget' => sub {
    my $rec = $driver->_get_registry_record('cm-list');
    ok $rec,              'list_view has a registry record';
    ok $rec->{widget},    'list_view has a native widget';
    ok $rec->{tree_view}, 'list_view has a GtkTreeView';
    ok $rec->{store},     'list_view has a GtkListStore';
    is $driver->_cell_text( [ 'AP-01', 'Apples' ], { label => 'Fruit' }, 1 ), 'Apples', 'cell values format correctly';
};
subtest 'static context menu resolves on buttons' => sub {
    my $rec   = $driver->_get_registry_record('cm-button');
    my $items = $driver->_context_menu_items( $rec, $rec->{widget}, 5, 5 );
    is scalar @$items,     1,              'static descriptor produced one item';
    is $items->[0]{label}, 'Quick Action', 'label is preserved';
};
subtest 'context menu on a button creates a popover' => sub {
    my $rec = $driver->_get_registry_record('cm-button');
    $driver->_show_context_menu( $rec, $rec->{widget}, 5, 5 );
    pump_events();
    ok $rec->{context_popover},                                     'button popover is created';
    ok $rec->{context_callbacks} && @{ $rec->{context_callbacks} }, 'popover keeps its callbacks alive';
    Uji::Driver::GTK4::gtk_popover_popdown( $rec->{context_popover} );
    Uji::Driver::GTK4::gtk_widget_unparent( $rec->{context_popover} );
    delete $rec->{context_popover};
    pump_events();
};

sub _row_widget_y ( $rec, $row_index ) {
    for my $y ( 0 .. 200 ) {
        my $t = $driver->_list_view_target_at( $rec, $rec->{tree_view}, 20, $y );
        return $y if $t && $t->{index} == $row_index;
    }
    return undef;
}
subtest 'list_view context menu target follows the clicked row' => sub {
    my $rec = $driver->_get_registry_record('cm-list');
    my $y   = _row_widget_y( $rec, 0 );
    ok defined $y, 'found widget-relative y for first row';
    my $target = $driver->_list_view_target_at( $rec, $rec->{tree_view}, 20, $y );
    ok $target, 'clicked row produces a target hash';
    is $target->{sku},   'AP-01', 'target carries column values by label';
    is $target->{index}, 0,       'target carries the row index';
    my $items = $driver->_context_menu_items( $rec, $rec->{tree_view}, 20, $y );
    is scalar @$items, 3, 'dynamic descriptor produced all items';
    like $items->[0]{label}, qr/Restock/, 'callback saw the target row';

    # Clicking the header area should not resolve to a data row.
    my $header_target = $driver->_list_view_target_at( $rec, $rec->{tree_view}, 20, 2 );
    ok !$header_target, 'header click does not map to a row';
};
subtest 'list_view context menu creates a popover' => sub {
    my $rec = $driver->_get_registry_record('cm-list');
    my $y   = _row_widget_y( $rec, 0 );
    $driver->_show_context_menu( $rec, $rec->{tree_view}, 20, $y );
    pump_events();
    ok $rec->{context_popover}, 'list_view popover is created';
};
subtest 'context menu action dispatches a portable message' => sub {
    my $rec = $driver->_get_registry_record('cm-button');
    $driver->_show_context_menu( $rec, $rec->{widget}, 5, 5 );
    pump_events();
    my $cb = $rec->{context_callbacks}[0];
    ok $cb, 'action callback is registered';
    $cb->( undef, undef );
    my @messages = drain_messages();
    is scalar @messages,   1,       'one action message was queued';
    is $messages[0]{type}, 'QUICK', 'action message type is preserved';
    ok !$rec->{context_popover}, 'popover is dismissed after action dispatch';
};
subtest 'one-argument context menu callbacks work without arity errors' => sub {
    my $node = Uji::list_view(
        id           => 'cm-arity',
        columns      => [ { label => 'Name', width => 100 } ],
        rows         => [ ['One'] ],
        context_menu => sub ($target) {
            return [ { label => 'Pick', on_click => { type => 'PICK', name => $target->{name} } } ];
        }
    );
    my $layout2 = Uji::Layout->new( driver => $driver );
    $driver->mount_widget( $node, 'cmw' );
    $layout2->compute( $driver->_get_registry_record('cmw')->{node} );
    $driver->mount_children( $driver->_get_registry_record('cmw')->{node} );
    pump_events(4);
    my $rec   = $driver->_get_registry_record('cm-arity');
    my $y     = _row_widget_y( $rec, 0 );
    my $items = $driver->_context_menu_items( $rec, $rec->{tree_view}, 10, $y );
    is scalar @$items,              1,     '1-arg callback resolved one item';
    is $items->[0]{on_click}{name}, 'One', 'target values reached the callback';
};
subtest 'list_view row updates replace rather than duplicate rows' => sub {
    my $rec      = $driver->_get_registry_record('cm-list');
    my $new_node = Uji::list_view(
        id      => 'cm-list',
        columns => [ { label => 'SKU', width => 90 }, { label => 'Fruit', width => 140 } ],
        rows    => [ [ 'XX-99', 'Cherries' ] ]
    );
    $driver->update_registry($new_node);
    $driver->set_prop( 'cm-list', 'rows', $new_node );
    pump_events(4);
    my $y      = _row_widget_y( $rec, 0 );
    my $target = $driver->_list_view_target_at( $rec, $rec->{tree_view}, 20, $y );
    is $target->{sku}, 'XX-99', 'store was cleared and repopulated with new data';
    my $missing = $driver->_list_view_target_at( $rec, $rec->{tree_view}, 20, ( $y // 0 ) + 30 );
    ok !$missing, 'old duplicate row is gone';
};
subtest 'virtual list_view materialises pages and honours scroll_to_row' => sub {
    my @generated;
    my $node = Uji::list_view(
        id            => 'cm-virtual',
        virtual       => 1,
        row_count     => 1000,
        w             => 300,
        h             => 200,
        flex          => 1,
        columns       => [ { label => 'ID', width => 80 }, { label => 'Name', width => 140 } ],
        on_row        => sub ($idx) { push @generated, $idx; { id => $idx, name => "row$idx" } },
        scroll_to_row => 500
    );
    my $layout2 = Uji::Layout->new( driver => $driver );
    $driver->mount_widget( $node, 'cmw' );
    $layout2->compute( $driver->_get_registry_record('cmw')->{node} );
    $driver->mount_children( $driver->_get_registry_record('cmw')->{node} );
    pump_events(4);
    my $rec = $driver->_get_registry_record('cm-virtual');
    ok $rec->{virtual}, 'virtual flag reached the driver';
    is $rec->{virtual_page}, 200, 'virtual page is capped at 200 rows';
    cmp_ok scalar(@generated), '>=', 200, 'on_row generated a full materialised page';
    ok defined $rec->{adj} && defined $rec->{scrollbar}, 'virtual scrollbar is wired';
    is $rec->{virtual_offset}, 400, 'scroll_to_row materialises the window around row 500';
    my $row = $driver->_list_view_row_at( $rec, $rec->{virtual_offset} );
    is $row->{name}, 'row400', 'first materialised row comes from the jumped window';
    my $jumped = Uji::list_view(
        id            => 'cm-virtual',
        virtual       => 1,
        row_count     => 1000,
        columns       => [ { label => 'ID', width => 80 }, { label => 'Name', width => 140 } ],
        on_row        => sub ($idx) { { id => $idx, name => "row$idx" } },
        scroll_to_row => 900
    );
    $driver->update_registry($jumped);
    $driver->set_prop( 'cm-virtual', 'scroll_to_row', 900 );
    pump_events(4);
    is $rec->{virtual_offset}, 800, 'scroll_to_row patch moves the materialised window';
    $row = $driver->_list_view_row_at( $rec, $rec->{virtual_offset} );
    is $row->{name}, 'row800', 'row data follows the jump';
};
subtest 'custom cells and selection survive row refreshes' => sub {
    my @checks;
    my @edits;
    my $node = Uji::list_view(
        id      => 'cm-cells',
        columns => [
            { label => 'Task',     width => 120 },
            { label => 'Load',     width => 120, type     => 'progress_bar' },
            { label => 'State',    width => 100, type     => 'badge' },
            { label => 'Editable', width => 120, editable => 1 }
        ],
        rows => [
            { task => 'alpha', load => 42, state => 'ok',  editable => 'first',  checked => 0 },
            { task => 'beta',  load => 80, state => 'bad', editable => 'second', checked => 1 }
        ],
        checkboxes  => 1,
        selected    => [1],
        multiselect => 1,
        on_check    => sub ( $idx, $row, $checked ) { push @checks, [ $idx, $checked ]; return },
        on_edit     => sub ( $idx, $col, $text ) { push @edits, [ $idx, $col, $text ];  return }
    );
    my $layout2 = Uji::Layout->new( driver => $driver );
    $driver->mount_widget( $node, 'cmw' );
    $layout2->compute( $driver->_get_registry_record('cmw')->{node} );
    $driver->mount_children( $driver->_get_registry_record('cmw')->{node} );
    pump_events(4);
    my $rec = $driver->_get_registry_record('cm-cells');
    ok $rec->{callbacks} && @{ $rec->{callbacks} } >= 4, 'checkbox and editable renderers registered their callbacks';
    is $driver->_cell_text( { load  => 42 },   { label => 'Load',  type => 'progress_bar' }, 1 ), '42', 'progress cell renders its numeric value';
    is $driver->_cell_text( { state => 'ok' }, { label => 'State', type => 'badge' },        2 ), 'ok', 'badge cell renders its text';
    my @indices = @{ $driver->_list_view_selected_indices($rec) };
    is \@indices, [1], 'initial multi-selection reached GtkTreeSelection';

    # Firing the checkbox renderer's 'toggled' callback must not die on arity
    # (GtkCellRendererToggle passes a path string, unlike generic void signals).
    my $check_cb = $rec->{callbacks}[0];
    my $ok       = eval { $check_cb->( $rec->{tree_view}, '0', undef ); 1 };
    ok $ok, 'checkbox toggled callback accepts its native three-argument signature' or diag $@;
    is scalar @checks, 1, 'checkbox toggle dispatched on_check once';
    is $checks[0][0],  0, 'checkbox toggle reports the clicked row index';
    my $updated = Uji::list_view(
        id      => 'cm-cells',
        columns => $node->columns,
        rows    => [
            { task => 'alpha2', load => 50, state => 'ok',  editable => 'first2',  checked => 0 },
            { task => 'beta2',  load => 90, state => 'bad', editable => 'second2', checked => 1 }
        ],
        checkboxes  => 1,
        selected    => [1],
        multiselect => 1
    );
    $driver->update_registry($updated);
    $driver->set_prop( 'cm-cells', 'rows', $updated );
    pump_events(4);
    my $y      = _row_widget_y( $rec, 1 );
    my $target = $driver->_list_view_target_at( $rec, $rec->{tree_view}, 20, $y );
    is $target->{task},                            'beta2', 'store was repopulated without duplicating old rows';
    is $driver->_list_view_selected_indices($rec), [1],     'selection is restored after a row update';
};
subtest 'multi-row selection survives row repopulation without spurious callbacks' => sub {
    my @select_dispatches;
    my $on_select = sub ( $indices, $rows ) {
        push @select_dispatches, [@$indices];
        return;
    };
    my $node = Uji::list_view(
        id          => 'cm-persist',
        columns     => [ { label => 'PID', width => 80 }, { label => 'Name', width => 120 } ],
        rows        => [ { pid => '1000', name => 'alpha' }, { pid => '2000', name => 'beta' }, { pid => '3000', name => 'gamma' } ],
        multiselect => 1,
        selected    => [ 0, 2 ],
        on_select   => $on_select
    );
    my $layout2 = Uji::Layout->new( driver => $driver );
    $driver->mount_widget( $node, 'cmw' );
    $layout2->compute( $driver->_get_registry_record('cmw')->{node} );
    $driver->mount_children( $driver->_get_registry_record('cmw')->{node} );
    pump_events(4);
    drain_messages();
    my $rec = $driver->_get_registry_record('cm-persist');
    is $driver->_list_view_selected_indices($rec), [ 0, 2 ], 'initial multi-selection is present';
    @select_dispatches = ();

    # A redraw replaces every row while the model keeps the same selection.
    my $updated = Uji::list_view(
        id          => 'cm-persist',
        columns     => $node->columns,
        rows        => [ { pid => '1000', name => 'ALPHA' }, { pid => '2000', name => 'BETA' }, { pid => '3000', name => 'GAMMA' } ],
        multiselect => 1,
        selected    => [ 0, 2 ],
        on_select   => $on_select
    );
    $driver->update_registry($updated);
    $driver->set_prop( 'cm-persist', 'rows', $updated );
    for ( 1 .. 4 ) {
        $driver->poll_events;
        select undef, undef, undef, 0.02;
    }

    # gtk_list_store_clear() emits GtkTreeSelection::changed with an empty
    # selection. Without suppression that dispatches on_select([], []), which
    # makes the model clear the real selection on the following render.
    is scalar @select_dispatches,                  0,        'clearing and refilling the store dispatches no on_select callbacks';
    is $driver->_list_view_selected_indices($rec), [ 0, 2 ], 'multi-selection is retained after row repopulation';
    my @messages = drain_messages();
    is scalar @messages, 0, 'no selection messages were queued during repopulation';
};
for my $id (qw[cm-button cm-list]) {
    my $rec = $driver->_get_registry_record($id);
    if ( $rec && $rec->{context_popover} ) {
        Uji::Driver::GTK4::gtk_popover_popdown( $rec->{context_popover} );
        Uji::Driver::GTK4::gtk_widget_unparent( $rec->{context_popover} );
        delete $rec->{context_popover};
    }
}
my $win = $driver->_get_registry_record('cmw')->{widget};
Uji::Driver::GTK4::gtk_window_close($win) if $win;
pump_events();
done_testing;
