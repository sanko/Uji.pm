use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Uji;
use Uji::Layout;
use Uji::Reconciler;
use Uji::Driver;
use Acme::Parataxis::Channel;
skip_all 'GTK4 backend requires Linux runtime libraries' unless $^O eq 'linux';
my $AVAILABLE = eval {
    require Uji::Driver::GTK4;
    require Uji::Draw::GTK4;
    1;
};
skip_all "GTK4 backend unavailable: $@" unless $AVAILABLE;
my $channel = Acme::Parataxis::Channel->new( capacity => 1024 );
my $driver  = Uji::Driver::GTK4->new;
my $READY   = eval { $driver->init($channel); 1 };
skip_all "GTK4 display unavailable: $@" unless $READY;

sub drain_messages {
    my @messages;
    push @messages, $channel->get while $channel->size;
    return @messages;
}

sub poll_only ( $count = 4 ) {
    for ( 1 .. $count ) {
        $driver->poll_events;
        select undef, undef, undef, 0.02;
    }
}

sub pump_events ( $count = 10 ) {
    poll_only($count);
    drain_messages();
}
my $view = sub {
    Uji::window(
        id    => 'gw',
        title => 'Widget test',
        w     => 420,
        h     => 640,
        child => Uji::column(
            padding  => 8,
            spacing  => 4,
            children => [
                Uji::text( 'Hello, World!', id => 'lbl' ),
                Uji::text_input( id => 'ti', value => 'hello', maxlength => 20, on_input => sub ($t) { { type => 'INPUT', value => $t } } ),
                Uji::password( id => 'pw', value => 'secret', on_input => sub ($t) { { type => 'SECRET', value => $t } } ),
                Uji::multiline_text( id => 'ml', value => "line one\nline two", on_input => sub ($t) { { type => 'MULTI', value => $t } } ),
                Uji::slider( id => 'sl', value => 50, min => 0, max => 100, step => 5, on_change => sub ($v) { { type => 'LEVEL', value => $v } } ),
                Uji::checkbox( id => 'cb', label => 'Check me', checked => 0, on_toggle => sub ($v) { { type => 'CHECK', value => $v } } ),
                Uji::toggle_switch( id => 'ts', label => 'Switch', checked => 1, on_toggle => sub ($v) { { type => 'SWITCH', value => $v } } ),
                Uji::radio_group(
                    id        => 'rg',
                    value     => 'b',
                    options   => [ { value => 'a', label => 'Red' }, { value => 'b', label => 'Green' }, { value => 'c', label => 'Blue' } ],
                    on_select => sub ($v) { { type => 'COLOR', value => $v } }
                ),
                Uji::combo_box(
                    id       => 'cbx',
                    editable => 1,
                    options  => [
                        { value => 'Apple', label => 'Apple' }, { value => 'Banana', label => 'Banana' }, { value => 'Cherry', label => 'Cherry' }
                    ],
                    value     => 'Apple',
                    on_select => sub ($v) { { type => 'COMBO',       value => $v } },
                    on_input  => sub ($t) { { type => 'COMBO_INPUT', value => $t } }
                )
            ]
        )
    );
};
my $vtree  = $view->();
my $layout = Uji::Layout->new( driver => $driver );
$driver->mount($vtree);
$layout->compute( $vtree, 0, 0, 420, 640 );
$driver->mount_children($vtree);
pump_events();
sub widget_of ($id) { $driver->_get_registry_record($id)->{widget} }

sub radio_by_value ($value) {
    my $kids = $driver->_get_registry_record('rg')->{node}->children;
    for my $kid (@$kids) {
        return $driver->_get_registry_record( $kid->id )->{widget} if $kid->value eq $value;
    }
    return undef;
}

sub combo_node ($value) {
    return Uji::combo_box(
        id        => 'cbx',
        editable  => 1,
        options   => [ { value => 'Apple', label => 'Apple' }, { value => 'Banana', label => 'Banana' }, { value => 'Cherry', label => 'Cherry' } ],
        value     => $value,
        on_select => sub ($v) { { type => 'COMBO',       value => $v } },
        on_input  => sub ($t) { { type => 'COMBO_INPUT', value => $t } }
    );
}
subtest 'input widgets, sliders, checkboxes and radios have native controls' => sub {
    for my $id (qw[ti pw ml sl cb ts cbx]) {
        my $rec = $driver->_get_registry_record($id);
        ok $rec,           "$id has a registry record";
        ok $rec->{widget}, "$id has a native GTK widget";
    }
    my $rg = $driver->_get_registry_record('rg');
    ok $rg,            'radio_group has a registry record';
    ok !$rg->{widget}, 'radio_group itself is structural';
    is scalar @{ $rg->{node}->children }, 3, 'radio_group has three radio children';
    for my $value (qw[a b c]) {
        ok radio_by_value($value), "radio $value has a native GTK widget";
    }
};
subtest 'initial model values reach the native controls' => sub {
    is Uji::Driver::GTK4::gtk_editable_get_text( widget_of('ti') ),           'hello',  'text_input initial value reached GtkEntry';
    is Uji::Driver::GTK4::gtk_editable_get_text( widget_of('pw') ),           'secret', 'password initial value reached GtkEntry';
    is Uji::Driver::GTK4::gtk_check_button_get_active( widget_of('cb') ),     0,        'checkbox initial state reached GtkCheckButton';
    is Uji::Driver::GTK4::gtk_check_button_get_active( widget_of('ts') ),     1,        'toggle switch initial state reached GtkCheckButton';
    is int Uji::Driver::GTK4::gtk_range_get_value( widget_of('sl') ),         50,       'slider initial value reached GtkScale';
    is Uji::Driver::GTK4::gtk_check_button_get_active( radio_by_value('b') ), 1,        'radio_group selects the model value';
    is Uji::Driver::GTK4::gtk_check_button_get_active( radio_by_value('a') ), 0,        'other radios in the group stay inactive';
    is Uji::Driver::GTK4::gtk_combo_box_get_active( widget_of('cbx') ),       0,        'editable combo applies its initial model value at mount';
};
subtest 'GTK value-change signals dispatch portable actions' => sub {
    drain_messages();
    Uji::Driver::GTK4::gtk_editable_set_text( widget_of('ti'), 'typed' );
    Uji::Driver::GTK4::gtk_check_button_set_active( widget_of('cb'), 1 );
    Uji::Driver::GTK4::gtk_range_set_value( widget_of('sl'), 75 );
    Uji::Driver::GTK4::gtk_check_button_set_active( radio_by_value('c'), 1 );
    poll_only(4);

    # gtk_editable_set_text internally clears then inserts, so GTK emits
    # `changed` twice; the last emission carries the final text.
    my %by_type;
    $by_type{ $_->{type} } = $_ for drain_messages();
    is [ sort keys %by_type ],   [ sort qw[INPUT CHECK LEVEL COLOR] ], 'all four widget signals dispatch portable actions';
    is $by_type{INPUT}{value},   'typed',                              'on_input carries the edited text';
    is $by_type{'CHECK'}{value}, 1,                                    'on_toggle carries the checkbox state';
    is $by_type{LEVEL}{value},   75,                                   'on_change carries the slider value';
    is $by_type{COLOR}{value},   'c',                                  'radio on_select carries the selected value';
};
subtest 'set_prop updates native controls without re-emitting actions' => sub {
    drain_messages();
    $driver->set_prop( 'ti', 'value',   'patched' );
    $driver->set_prop( 'pw', 'value',   'new secret' );
    $driver->set_prop( 'ml', 'value',   'replaced' );
    $driver->set_prop( 'cb', 'checked', 0 );
    $driver->set_prop( 'ts', 'checked', 0 );
    $driver->set_prop( 'sl', 'value',   25 );
    $driver->set_prop( 'rg', 'value',   'a' );
    pump_events(4);
    is Uji::Driver::GTK4::gtk_editable_get_text( widget_of('ti') ),           'patched',    'text_input value patched';
    is Uji::Driver::GTK4::gtk_editable_get_text( widget_of('pw') ),           'new secret', 'password value patched';
    is Uji::Driver::GTK4::gtk_check_button_get_active( widget_of('cb') ),     0,            'checkbox state patched';
    is Uji::Driver::GTK4::gtk_check_button_get_active( widget_of('ts') ),     0,            'toggle switch state patched';
    is int Uji::Driver::GTK4::gtk_range_get_value( widget_of('sl') ),         25,           'slider value patched';
    is Uji::Driver::GTK4::gtk_check_button_get_active( radio_by_value('a') ), 1,            'radio_group value patch selects the matching radio';
    is Uji::Driver::GTK4::gtk_check_button_get_active( radio_by_value('c') ), 0,            'radio_group value patch deselects the previous radio';
    is [ drain_messages() ],                                                  [],           'programmatic patches do not emit actions';
};
subtest 'editable combo survives repeated user selections and model echoes' => sub {
    my $combo = widget_of('cbx');
    for my $case ( [ 1, 'Banana' ], [ 2, 'Cherry' ], [ 1, 'Banana' ] ) {
        my ( $index, $value ) = @$case;

        # A real popup selection changes the native index and dispatches the
        # portable action. The reconciler then echoes the new model value.
        drain_messages();
        Uji::Driver::GTK4::gtk_combo_box_set_active( $combo, $index );
        poll_only(2);
        my @messages = drain_messages();
        my ($selected) = grep { $_->{type} eq 'COMBO' } @messages;
        ok $selected, "native selection of $value dispatches on_select";
        is $selected->{value}, $value, "on_select carries $value";
        $driver->update_registry( combo_node($value) );
        $driver->set_prop( 'cbx', 'value', $value );
        is Uji::Driver::GTK4::gtk_combo_box_get_active($combo),           $index, "model echo keeps $value selected";
        is Uji::Driver::GTK4::gtk_combo_box_text_get_active_text($combo), $value, "entry still displays $value after the echo";
        is [ drain_messages() ],                                          [],     'echoed combo value emits no extra action';
    }

    # Values that are not in the option list remain free-form entry text.
    $driver->update_registry( combo_node('Durian') );
    $driver->set_prop( 'cbx', 'value', 'Durian' );
    my $child = Uji::Driver::GTK4::gtk_combo_box_get_child($combo);
    is Uji::Driver::GTK4::gtk_combo_box_get_active($combo), -1,       'free-form combo value clears the option selection';
    is Uji::Driver::GTK4::gtk_editable_get_text($child),    'Durian', 'free-form combo value still reaches the entry';
};
subtest 'echoed value patches preserve the typing cursor' => sub {
    my $entry = widget_of('ti');
    Uji::Driver::GTK4::gtk_editable_set_text( $entry, 'helloX' );
    Uji::Driver::GTK4::gtk_editable_set_position( $entry, 6 );
    is Uji::Driver::GTK4::gtk_editable_get_position($entry), 6, 'cursor sits after the typed character';
    drain_messages();
    $driver->set_prop( 'ti', 'value', 'helloX' );    # the reconciler echoes the user's own text
    is Uji::Driver::GTK4::gtk_editable_get_text($entry),     'helloX', 'echoed text is unchanged';
    is Uji::Driver::GTK4::gtk_editable_get_position($entry), 6,        'cursor stays after the typed character instead of snapping to the start';
    is [ drain_messages() ],                                 [],       'echoed patch emits no spurious input action';

    # A genuine model-driven change still updates the text, clamping the cursor.
    $driver->set_prop( 'ti', 'value', 'abc' );
    is Uji::Driver::GTK4::gtk_editable_get_text($entry),     'abc', 'external value change is applied';
    is Uji::Driver::GTK4::gtk_editable_get_position($entry), 3,     'cursor is clamped to the end of shorter replacement text';
    is [ drain_messages() ],                                 [],    'external patch also stays silent';
};
subtest 'capability props and flags apply to the right widget kind' => sub {
    $driver->set_prop( 'ti', 'readonly',  1 );
    $driver->set_prop( 'ti', 'maxlength', 4 );
    $driver->set_prop( 'sl', 'step',      10 );
    $driver->set_prop( 'cb', 'label',     'Renamed' );
    $driver->set_prop( 'gw', 'topmost',   1 );           # GTK4 has no portable keep-above API
    is Uji::Driver::GTK4::gtk_check_button_get_label( widget_of('cb') ), 'Renamed', 'checkbox label updated through the GtkCheckButton API';
    is int Uji::Driver::GTK4::gtk_range_get_value( widget_of('sl') ),    25,        'step change leaves the current slider value intact';
    ok 1, 'topmost is a documented no-op on GTK4';
};
subtest 'growing label text does not widen the window' => sub {
    my $win    = widget_of('gw');
    my $before = Uji::Driver::GTK4::gtk_widget_get_width($win);
    ok $before > 0, 'window is realized and measurable';

    # A live "Hello, <name>!" style label must ellipsize rather than push the
    # GtkFixed/toplevel minimum wider as its text grows.
    $driver->set_prop( 'lbl', 'label', 'Hello, ' . ( 'X' x 200 ) . '!' );
    pump_events(6);
    my $after = Uji::Driver::GTK4::gtk_widget_get_width($win);
    is $after, $before, 'long label text leaves the window width unchanged';
};
subtest 'window constraints use declared limits and clear cleanly' => sub {
    my $win = widget_of('gw');
    pump_events(4);

    # Mirror the reconciler: it installs the new node before calling set_prop,
    # so the driver reads the declared limits from the registry's live node.
    my $install = sub (%limits) {
        my $node = Uji::window( id => 'gw', title => 'Widget test', w => 420, h => 640, %limits, child => Uji::column( children => [] ) );
        $driver->update_registry($node);
        for my $p (qw[min_w min_h max_w max_h]) {
            $driver->set_prop( 'gw', $p, $node->$p // 0 );
        }
    };

    # Toggle constraints on with the same props hello_world.pl binds.
    $install->( min_w => 300, min_h => 200, max_w => 500, max_h => 620 );
    my ( $rq_w, $rq_h ) = ( 0, 0 );
    Uji::Driver::GTK4::gtk_widget_get_size_request( $win, \$rq_w, \$rq_h );
    is [ $rq_w, $rq_h ], [ 300, 200 ], 'GTK minimum comes from the declared props, not current bounds';

    # GTK enforces the minimum itself.
    Uji::Driver::GTK4::gtk_window_set_default_size( $win, 200, 120 );
    pump_events(4);
    cmp_ok Uji::Driver::GTK4::gtk_widget_get_width($win),  '>=', 300, 'window cannot be resized below min_w';
    cmp_ok Uji::Driver::GTK4::gtk_widget_get_height($win), '>=', 200, 'window cannot be resized below min_h';

    # GTK4 has no max-size API, so the driver clamps observed sizes back.
    Uji::Driver::GTK4::gtk_window_set_default_size( $win, 900, 900 );
    pump_events(8);
    cmp_ok Uji::Driver::GTK4::gtk_widget_get_width($win),  '<=', 500, 'window cannot be resized past max_w';
    cmp_ok Uji::Driver::GTK4::gtk_widget_get_height($win), '<=', 620, 'window cannot be resized past max_h';

    # Toggle constraints off: the GTK request must be fully cleared so the
    # window can shrink again instead of staying pinned at its previous size.
    $install->();
    ( $rq_w, $rq_h ) = ( 0, 0 );
    Uji::Driver::GTK4::gtk_widget_get_size_request( $win, \$rq_w, \$rq_h );
    is [ $rq_w, $rq_h ], [ -1, -1 ], 'clearing constraints removes the GTK minimum';
    Uji::Driver::GTK4::gtk_window_set_default_size( $win, 380, 300 );
    pump_events(6);
    cmp_ok Uji::Driver::GTK4::gtk_widget_get_width($win), '<=', 400, 'window can shrink once constraints are off (down to its content minimum)';
};
subtest 'flex layouts do not feed back into runaway window growth' => sub {
    my $view = sub {
        Uji::window(
            id    => 'gw-grow',
            title => 'stable',
            w     => 560,
            h     => 380,
            child => Uji::column(
                padding  => 16,
                spacing  => 12,
                children => [
                    Uji::row(
                        spacing  => 10,
                        children => [
                            Uji::text( 'My Application', id => 'grow-lbl' ),
                            Uji::spacer(), Uji::text_input( id => 'grow-in', value => '', flex => 1, min_w => 120, max_w => 240 )
                        ]
                    ),
                    Uji::multiline_text( id => 'grow-ml', value => "one\ntwo\nthree", rows => 5, flex => 1 ),
                    Uji::status_text('status')
                ]
            )
        );
    };
    my $v = $view->();
    $driver->mount($v);
    $layout->compute( $v, 0, 0, 560, 380 );
    $driver->mount_children($v);
    pump_events(6);
    my $win    = widget_of('gw-grow');
    my $client = $driver->_client_widget('gw-grow');
    my @size   = (
        Uji::Driver::GTK4::gtk_widget_get_width($win),    Uji::Driver::GTK4::gtk_widget_get_height($win),
        Uji::Driver::GTK4::gtk_widget_get_width($client), Uji::Driver::GTK4::gtk_widget_get_height($client)
    );
    isnt $size[3], 0, 'client area is measurable';

    for my $i ( 1 .. 6 ) {

        # Simulate the app's RESIZE handler without any user interaction.
        $driver->sync_window_bounds($v);
        $layout->compute($v);
        my $move;
        $move = sub ($n) {
            $driver->move_widget( $n->id, $n->bx, $n->by, $n->bw, $n->bh ) unless $n->type eq 'window';
            $move->($_) for @{ $n->children };
        };
        $move->($v);
        pump_events(4);
        is [Uji::Driver::GTK4::gtk_widget_get_width($win),    Uji::Driver::GTK4::gtk_widget_get_height($win),
            Uji::Driver::GTK4::gtk_widget_get_width($client), Uji::Driver::GTK4::gtk_widget_get_height($client)
            ],
            \@size, "window and client size stay stable across relayout $i";
    }
    Uji::Driver::GTK4::gtk_window_close($win);
    pump_events(2);
};
Uji::Driver::GTK4::gtk_window_close( widget_of('gw') );
pump_events(2);
done_testing;
