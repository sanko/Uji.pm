use v5.40;
use blib;
use Uji qw[:all];
app(
    init => sub () {
        return ( { selected => 'b1', expanded => ['a'] }, undef );
    },
    update => sub ( $msg, $model ) {
        $model->{selected} = $msg->{value} if $msg->{type} eq 'SELECT_BRANCH';
        return ( $model, undef );
    },
    view => sub ($model) {
        window(
            title    => 'Uji TreeView Demo',
            w        => 340,
            h        => 460,
            centered => 1,
            child    => column(
                padding  => 15,
                spacing  => 12,
                children => [
                    text( 'Selected: ' . ( $model->{selected} // '(none)' ) ),
                    tree_view(
                        flex     => 1,
                        value    => $model->{selected},
                        expanded => $model->{expanded},
                        nodes    => [
                            {   value    => 'a',
                                label    => 'Alpha',
                                children => [ { value => 'a1', label => 'A-one' }, { value => 'a2', label => 'A-two' } ]
                            },
                            {   value    => 'b',
                                label    => 'Bravo',
                                children => [
                                    { value => 'b1', label => 'B-one' },
                                    { value => 'b2', label => 'B-two' },
                                    { value => 'b3', label => 'B-three' }
                                ]
                            },
                            { value => 'c', label => 'Charlie' }
                        ],
                        on_select => sub ($value) { { type => 'SELECT_BRANCH', value => $value } }
                    )
                ]
            )
        );
    }
)->run();
