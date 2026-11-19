use v5.40;
use lib 'lib';
use blib;
use Uji qw[:all];
$|++;
my $init = sub () {
    return (
        {   selected_sku => '',
            status       => 'Right-click any fruit or the button below to see custom menus.',
            inventory    => [
                { sku => 'AP-01', fruit => 'Apples',   stock => 15, price => 1.25 },
                { sku => 'BA-02', fruit => 'Bananas',  stock => 0,  price => 0.75 },
                { sku => 'CH-03', fruit => 'Cherries', stock => 8,  price => 4.50 }
            ]
        },
        undef
    );
};
my $update = sub ( $msg, $model ) {
    my $m = {%$model};
    my $t = $msg->{type};
    if ( $t eq 'RESTOCK' ) {
        for my $item ( @{ $m->{inventory} } ) {
            if ( $item->{sku} eq $msg->{sku} ) {
                $item->{stock} += 10;
                $m->{status} = "Restocked $item->{fruit} (+10).";
                last;
            }
        }
    }
    elsif ( $t eq 'DISCONTINUE' ) {
        $m->{inventory} = [ grep { $_->{sku} ne $msg->{sku} } @{ $m->{inventory} } ];
        $m->{status}    = "Discontinued item SKU $msg->{sku}.";
    }
    elsif ( $t eq 'RESET_ALL' ) {
        $m->{status} = "All inventory counts reset.";
    }
    return ( $m, undef );
};
my $view = sub ($model) {
    window(
        title    => 'Uji Context Menu Demo',
        w        => 560,
        h        => 380,
        centered => 1,
        child    => column(
            padding  => 16,
            spacing  => 12,
            children => [
                text('Right-click any item in the table for an item-specific popup:'),
                list_view(
                    columns => [
                        { label => 'SKU',   width => 90 },
                        { label => 'Fruit', width => 160 },
                        { label => 'Stock', width => 80, align  => 'center' },
                        { label => 'Price', width => 90, format => '$%0.2f', align => 'right' }
                    ],
                    rows         => [ map { [ $_->{sku}, $_->{fruit}, $_->{stock}, $_->{price} ] } @{ $model->{inventory} } ],
                    flex         => 1,
                    context_menu =>    # Dynamic context menu: inspected target is the row that was right-clicked!
                        sub ($target) {
                        if ( !$target ) {

                            # Right-clicked empty table space
                            return [ { label => 'Reset All Stock', on_click => { type => 'RESET_ALL' } } ];
                        }

                        # Right-clicked a specific fruit
                        my $sku   = $target->{sku};
                        my $fruit = $target->{fruit};
                        return [
                            { label     => "Restock '$fruit' (+10)", on_click => { type => 'RESTOCK', sku => $sku } },
                            { separator => 1 },
                            { label     => "Discontinue '$fruit'", on_click => { type => 'DISCONTINUE', sku => $sku } }
                        ];
                        }
                ),
                row(
                    spacing  => 10,
                    children => [
                        button(
                            label        => 'Right-click me too!',
                            context_menu => [                        # Static menu is easy
                                { label => 'Quick Action 1',     on_click => { type => 'RESET_ALL' } }, { separator => 1 },
                                { label => 'Help & Diagnostics', enabled  => 0 }
                            ]
                        ),
                        spacer( flex => 1 )
                    ]
                ),
                separator(),
                status_text( $model->{status} )
            ]
        )
    );
};
app( init => $init, update => $update, view => $view )->run();
