use v5.40;
use FindBin;
use lib "$FindBin::Bin", "$FindBin::Bin/../lib", "$FindBin::Bin/lib";
use blib;
use Test2::V0;
use Uji;
use Uji::Node::Radio;

subtest 'radio group start has a portable name without losing the original' => sub {
    is Uji::Node::Radio->new( first => 1 )->is_group_start, 1, 'original first still marks the group start';
    is Uji::Node::Radio->new( group_start => 1 )->is_group_start, 1, 'group_start alias marks the group start';
    is Uji::Node::Radio->new( group_start => 1 )->first, 1, 'alias feeds the original reader';
    is Uji::Node::Radio->new->is_group_start, 0, 'defaults to not-a-group-start';
};

subtest 'list view accepts behavioural aliases for native-flavoured fields' => sub {
    my $virtual = Uji::list_view( virtual_rows => 1, row_count => 100 );
    is $virtual->virtual_rows,   1,   'virtual_rows reader';
    is $virtual->virtual,        1,   'alias sets the original virtual field';
    is $virtual->total_row_count, 100, 'virtual row count still works';

    my $checks = Uji::list_view( row_checkboxes => 1 );
    is $checks->row_checkboxes, 1, 'row_checkboxes reader';
    is $checks->checkboxes,     1, 'alias sets the original checkboxes field';

    my $reorder = Uji::list_view( can_reorder_columns => 0 );
    is $reorder->can_reorder_columns, 0, 'can_reorder_columns reader';
    is $reorder->column_reorder,      0, 'alias disables the original column_reorder field';

    my $multi = Uji::list_view( can_select_multiple => 1 );
    is $multi->can_select_multiple, 1, 'can_select_multiple reader';
    is $multi->multiselect,         1, 'alias enables the original multiselect field';

    is Uji::list_view( virtual => 1 )->virtual_rows, 1, 'original field still reflected by alias';
};

done_testing;
