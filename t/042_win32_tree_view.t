use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Uji;
use Uji::Driver::Win32;
use Uji::Layout;
use Uji::Reconciler;
use Acme::Parataxis::Channel;
use Affix  qw[:memory :types :core];
use Encode qw[decode];
skip_all 'Win32 only' unless $^O eq 'MSWin32';
typedef TVITEMW_TEST => Struct [
    mask           => UInt,
    hItem          => Size_t,
    state          => UInt,
    stateMask      => UInt,
    pszText        => Pointer [Void],
    cchTextMax     => Int,
    iImage         => Int,
    iSelectedImage => Int,
    cChildren      => Int,
    lParam         => SSize_t
];
my $TVM_DELETEITEM    = 0x1101;
my $TVM_EXPAND        = 0x1102;
my $TVM_GETNEXTITEM   = 0x110A;
my $TVM_SELECTITEM    = 0x110B;
my $TVM_GETITEMSTATE  = 0x1127;
my $TVM_INSERTITEMW   = 0x1132;
my $TVM_GETITEMW      = 0x113E;
my $TVM_ENSUREVISIBLE = 0x1114;
my $TVGN_ROOT         = 0x0;
my $TVGN_NEXT         = 0x1;
my $TVGN_CHILD        = 0x4;
my $TVGN_CARET        = 0x9;
my $TVIS_SELECTED     = 0x2;
my $TVIS_EXPANDED     = 0x20;
my $TVN_SELCHANGEDW   = -451;
my $channel           = Acme::Parataxis::Channel->new( capacity => 1024 );
my $drv               = Uji::Driver::Win32->new;
$drv->init($channel);
ok $drv->supports('tree_view'), 'Win32 advertises native tree_view support';
my @nodes = (
    { value => 'a', label => 'Alpha', children => [ { value => 'a1', label => 'A-one' }, { value => 'a2', label => 'A-two' } ] },
    {   value    => 'b',
        label    => 'Bravo',
        children => [ { value => 'b1', label => 'B-one' }, { value => 'b2', label => 'B-two' }, { value => 'b3', label => 'B-three' } ]
    },
    { value => 'c', label => 'Charlie' }
);
my $tree  = Uji::tree_view( value => 'b1', nodes => \@nodes, expanded => ['a'], on_select => sub ($v) { { type => 'SELECT', value => $v } } );
my $vtree = Uji::window( id => 'tv_main', title => 'TreeView Test', w => 320, h => 400, child => Uji::column( padding => 8, children => [$tree] ) );
$drv->mount($vtree);
my $layout = Uji::Layout->new( driver => $drv );
$layout->compute( $vtree, 0, 0, 320, 400 );
$drv->mount_children($vtree);
my $wrb  = $drv->_get_registry_record( $vtree->id );
my $tr   = $drv->_get_registry_record( $tree->id );
my $hwnd = $tr->{hwnd} or die 'tree_view has no HWND';
subtree: {
    my $class = '';
    my $buf   = malloc(128);
    Uji::Driver::Win32::GetClassNameW( $hwnd, $buf, 64 );
    $class = decode( 'UTF-16LE', Affix::raw( $buf, 128 ) );
    $class =~ s/\x00.*//s;
    free($buf);
    is $class, 'SysTreeView32', 'mounts a native SysTreeView32';
}
is Uji::Driver::Win32::SendMessageW( $hwnd, 0x1105, 0, 0 ), 8, 'all eight nodes were inserted';
my $alpha_h = Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETNEXTITEM, $TVGN_ROOT, 0 );
my $bravo_h = Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETNEXTITEM, $TVGN_NEXT, $alpha_h );
ok Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETITEMSTATE, $alpha_h, $TVIS_EXPANDED ) & $TVIS_EXPANDED,
    'expanded model value expands the native item';
my $bone_h = Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETNEXTITEM, $TVGN_CHILD, $bravo_h );
ok Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETITEMSTATE, $bone_h, $TVIS_SELECTED ) & $TVIS_SELECTED,
    'model value selects the matching native item';
item_lparam: {
    my $ptr  = malloc( sizeof( TVITEMW_TEST() ) );
    my $item = cast( $ptr, TVITEMW_TEST() );
    $item->{mask}  = 0x0004;    # TVIF_PARAM
    $item->{hItem} = $bone_h;
    Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETITEMW, 0, Affix::address($ptr) );
    is $item->{lParam}, 4, 'slot index round-trips through native lParam';
    free($ptr);
}
notify: {
    my $nm = "\0" x 152;
    substr( $nm, 0, 8 )   = pack( 'q<', $hwnd );                                          # NMHDR.hwndFrom
    substr( $nm, 8, 8 )   = pack( 'q<', $drv->_cid_for_node($tree) );
    substr( $nm, 16, 4 )  = pack( 'l<', $TVN_SELCHANGEDW );
    substr( $nm, 136, 8 ) = pack( 'q<', 7 );                                              # itemNew.lParam = Charlie
    my $buf = malloc(160);
    memcpy( $buf, $nm, 152 );
    $channel->get while $channel->size;
    Uji::Driver::Win32::SendMessageW( $wrb->{hwnd}, 0x004E, 0, Affix::address($buf) );    # WM_NOTIFY
    free($buf);
    my $msg = $channel->size ? $channel->get : undef;
    ok $msg, 'TVN_SELCHANGED dispatches on_select';
    is $msg->{value}, 'c', 'notification carries the portable selected value';
}
subtest 'set_prop and reconciliation drive the native tree' => sub {
    $drv->set_prop( $tree->id, 'value', 'a1' );
    my $aone_h = Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETNEXTITEM, $TVGN_CHILD, $alpha_h );
    ok Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETITEMSTATE, $aone_h, $TVIS_SELECTED ) & $TVIS_SELECTED,
        'set_prop value moves the native selection';
    my @more_nodes = ( @nodes, { value => 'd', label => 'Delta' } );
    my $new_tree   = Uji::tree_view( value => 'c', nodes => \@more_nodes, expanded => [ 'a', 'b' ] );
    $new_tree->set_id( $tree->id );
    $layout->compute( $new_tree, $tree->bx, $tree->by, $tree->bw, $tree->bh );
    Uji::Reconciler->new->patch( $tree, $new_tree, $drv );
    is Uji::Driver::Win32::SendMessageW( $hwnd, 0x1105, 0, 0 ), 9, 'added node reaches the native control';
    my $new_root_h = Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETNEXTITEM, $TVGN_ROOT, 0 );
    my $bravo2_h   = Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETNEXTITEM, $TVGN_NEXT, $new_root_h );
    my $charlie_h  = Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETNEXTITEM, $TVGN_NEXT, $bravo2_h );
    ok Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETITEMSTATE, $charlie_h, $TVIS_SELECTED ) & $TVIS_SELECTED,
        'reconciled value change moves the native selection';
    ok Uji::Driver::Win32::SendMessageW( $hwnd, $TVM_GETITEMSTATE, $bravo2_h, $TVIS_EXPANDED ) & $TVIS_EXPANDED,
        'reconciled expansion change expands Bravo';
};
Uji::Driver::Win32::SendMessageW( $wrb->{hwnd}, 0x0010, 0, 0 );    # WM_CLOSE
done_testing;
