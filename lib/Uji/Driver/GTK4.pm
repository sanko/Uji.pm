use v5.40;
use experimental 'class';
use Uji::Driver;
use Uji::Draw::GTK4;
use Uji::Layout;
use Acme::Parataxis::Future;
class Uji::Driver::GTK4 v0.0.1 : isa(Uji::Driver) {    # libgtk-4.so, libglib-2.0.so, libcairo.so
    use Affix qw[:memory :types :core];
    my $GTK          = 'libgtk-4.so.1';
    my $GOBJ         = 'libgobject-2.0.so.0';
    my $GLIB         = 'libglib-2.0.so.0';
    my %CAPABILITIES = map { $_ => 1 } qw[
        windows
        text_measure
        canvas
        pointer_events
        context_menus
        native_menus
        native_dialogs
        native_scrollbars
        virtual_rows
        cell_editing
        row_checkboxes
        column_reorder
        gridlines
        tree_view
    ];
    field $channel : reader;
    field $context;
    field $gtk_ready    = 0;
    field $registry     = {};
    field $surfaces     = {};
    field $by_widget    = {};
    field $last_size    = {};
    field $last_active  = {};
    field $buttons_down = {};
    field $main_window;
    field $suppress_events       = 0;     # programmatic set_prop must not re-emit widget signals
    field $dialog_callbacks      = [];    # keep async GAsyncReadyCallback closures alive until they fire
    field $mount_context         = {};    # enclosing scroll_view id for the node being registered
    field $menu_action_counter   = 0;
    field $menu_action_callbacks = {};    # surface id => [ callbacks ]
    field $pulse_source;                  # GLib timeout id for indeterminate progress bars
    field $pulse_callback;                # keep the GSourceFunc closure alive
    field $pulse_count : reader = 0;      # diagnostic: number of marquee pulses emitted
    affix $GTK, 'gtk_init_check',                      [ Pointer [Void], Pointer [Void] ]                                     => Int;
    affix $GTK, 'gtk_window_new',                      [Int]                                                                  => Pointer [Void];
    affix $GTK, 'gtk_window_set_title',                [ Pointer [Void], String ]                                             => Void;
    affix $GTK, 'gtk_window_get_title',                [ Pointer [Void] ]                                                     => String;
    affix $GTK, 'gtk_window_set_default_size',         [ Pointer [Void], Int, Int ]                                           => Void;
    affix $GTK, 'gtk_window_set_resizable',            [ Pointer [Void], Int ]                                                => Void;
    affix $GTK, 'gtk_window_maximize',                 [ Pointer [Void] ]                                                     => Void;
    affix $GTK, 'gtk_window_unmaximize',               [ Pointer [Void] ]                                                     => Void;
    affix $GTK, 'gtk_window_minimize',                 [ Pointer [Void] ]                                                     => Void;
    affix $GTK, 'gtk_window_unminimize',               [ Pointer [Void] ]                                                     => Void;
    affix $GTK, 'gtk_window_present',                  [ Pointer [Void] ]                                                     => Void;
    affix $GTK, 'gtk_window_close',                    [ Pointer [Void] ]                                                     => Void;
    affix $GTK, 'gtk_window_destroy',                  [ Pointer [Void] ]                                                     => Void;
    affix $GTK, 'gtk_window_is_active',                [ Pointer [Void] ]                                                     => Int;
    affix $GTK, 'gtk_window_set_child',                [ Pointer [Void], Pointer [Void] ]                                     => Void;
    affix $GTK, 'gtk_scrolled_window_new',             [ Pointer [Void], Pointer [Void] ]                                     => Pointer [Void];
    affix $GTK, 'gtk_scrolled_window_set_child',       [ Pointer [Void], Pointer [Void] ]                                     => Void;
    affix $GTK, 'gtk_scrolled_window_set_policy',      [ Pointer [Void], Int, Int ]                                           => Void;
    affix $GTK, 'gtk_scrolled_window_get_hscrollbar',  [ Pointer [Void] ]                                                     => Pointer [Void];
    affix $GTK, 'gtk_scrolled_window_get_vscrollbar',  [ Pointer [Void] ]                                                     => Pointer [Void];
    affix $GTK, 'gtk_scrolled_window_get_hadjustment', [ Pointer [Void] ]                                                     => Pointer [Void];
    affix $GTK, 'gtk_scrolled_window_get_vadjustment', [ Pointer [Void] ]                                                     => Pointer [Void];
    affix $GTK, 'gtk_adjustment_new',                  [ Double, Double, Double, Double, Double, Double ]                     => Pointer [Void];
    affix $GTK, 'gtk_adjustment_get_value',            [ Pointer [Void] ]                                                     => Double;
    affix $GTK, 'gtk_adjustment_set_value',            [ Pointer [Void], Double ]                                             => Void;
    affix $GTK, 'gtk_adjustment_set_page_size',        [ Pointer [Void], Double ]                                             => Void;
    affix $GTK, 'gtk_scrollbar_new',                   [ Int, Pointer [Void] ]                                                => Pointer [Void];
    affix $GTK, 'gtk_fixed_new',                       []                                                                     => Pointer [Void];
    affix $GTK, 'gtk_fixed_put',                       [ Pointer [Void], Pointer [Void], Double, Double ]                     => Void;
    affix $GTK, 'gtk_fixed_move',                      [ Pointer [Void], Pointer [Void], Double, Double ]                     => Void;
    affix $GTK, 'gtk_fixed_get_child_position',        [ Pointer [Void], Pointer [Void], Pointer [Double], Pointer [Double] ] => Void;
    affix $GTK, 'gtk_fixed_remove',                    [ Pointer [Void], Pointer [Void] ]                                     => Void;
    affix $GTK, 'gtk_widget_show',                     [ Pointer [Void] ]                                                     => Void;
    affix $GTK, 'gtk_widget_set_visible',              [ Pointer [Void], Int ]                                                => Void;
    affix $GTK, 'gtk_widget_set_hexpand',              [ Pointer [Void], Int ]                                                => Void;
    affix $GTK, 'gtk_widget_set_vexpand',              [ Pointer [Void], Int ]                                                => Void;
    affix $GTK, 'gtk_widget_set_sensitive',            [ Pointer [Void], Int ]                                                => Void;
    affix $GTK, 'gtk_widget_set_tooltip_text',         [ Pointer [Void], String ]                                             => Void;
    affix $GTK, 'gtk_widget_set_size_request',         [ Pointer [Void], Int, Int ]                                           => Void;
    affix $GTK, 'gtk_widget_get_width',                [ Pointer [Void] ]                                                     => Int;
    affix $GTK, 'gtk_widget_get_height',               [ Pointer [Void] ]                                                     => Int;
    affix $GTK, 'gtk_widget_get_size_request',         [ Pointer [Void], Pointer [Int], Pointer [Int] ]                       => Void;
    affix $GTK, 'gtk_widget_queue_draw',               [ Pointer [Void] ]                                                     => Void;
    affix $GTK, 'gtk_widget_activate',                 [ Pointer [Void] ]                                                     => Int;
    affix $GTK, 'gtk_label_new',                       [String]                                                               => Pointer [Void];
    affix $GTK, 'gtk_label_set_text',                  [ Pointer [Void], String ]                                             => Void;
    affix $GTK, 'gtk_label_set_ellipsize',             [ Pointer [Void], Int ]                                                => Void;
    affix $GTK, 'gtk_label_set_xalign',                [ Pointer [Void], Float ]                                              => Void;
    affix $GTK, 'gtk_label_set_yalign',                [ Pointer [Void], Float ]                                              => Void;
    affix $GTK, 'gtk_button_new_with_label',           [String]                                                               => Pointer [Void];
    affix $GTK, 'gtk_button_set_label',                [ Pointer [Void], String ]                                             => Void;
    affix $GTK, 'gtk_button_get_label',                [ Pointer [Void] ]                                                     => String;
    affix $GTK, 'gtk_drawing_area_new',                []                                                                     => Pointer [Void];
    affix $GTK, 'gtk_drawing_area_set_draw_func',
    [ Pointer [Void], Callback [ [ Pointer [Void], Pointer [Void], Int, Int, Pointer [Void] ] => Void ], Pointer [Void], Pointer [Void] ] => Void;
    affix $GTK, 'gtk_widget_add_controller',       [ Pointer [Void], Pointer [Void] ] => Void;
    affix $GTK, 'gtk_widget_grab_focus',           [ Pointer [Void] ]                 => Void;
    affix $GTK, 'gtk_event_controller_motion_new', []                                 => Pointer [Void];
    affix $GTK, 'gtk_gesture_click_new',           []                                 => Pointer [Void];
    affix $GTK, 'gtk_gesture_single_set_button',   [ Pointer [Void], UInt ]           => Void;

    # Popover-based context menus. GTK4 removed GtkMenu, so a GtkPopover with a
    # vertical box of action buttons stands in for the portable menu descriptor.
    affix $GTK, 'gtk_popover_new',             []                                 => Pointer [Void];
    affix $GTK, 'gtk_widget_set_parent',       [ Pointer [Void], Pointer [Void] ] => Void;
    affix $GTK, 'gtk_widget_unparent',         [ Pointer [Void] ]                 => Void;
    affix $GTK, 'gtk_popover_set_child',       [ Pointer [Void], Pointer [Void] ] => Void;
    affix $GTK, 'gtk_popover_set_pointing_to', [ Pointer [Void], Pointer [Void] ] => Void;
    affix $GTK, 'gtk_popover_popup',           [ Pointer [Void] ]                 => Void;
    affix $GTK, 'gtk_popover_popdown',         [ Pointer [Void] ]                 => Void;
    affix $GTK, 'gtk_box_new',                 [ Int, Int ]                       => Pointer [Void];
    affix $GTK, 'gtk_box_append',              [ Pointer [Void], Pointer [Void] ] => Void;
    affix $GTK, 'gtk_box_prepend',             [ Pointer [Void], Pointer [Void] ] => Void;
    affix $GTK, 'gtk_box_remove',              [ Pointer [Void], Pointer [Void] ] => Void;
    affix $GTK, 'gtk_separator_new',           [Int]                              => Pointer [Void];
    typedef UjiGdkRectangle => Struct [ x => Int, y => Int, width => Int, height => Int ];
    affix $GOBJ, 'g_type_from_name', [String] => Int;

    # Deprecated GtkTreeView/GtkListStore are still shipped by GTK4 and give us
    # a simple, dependable way to render portable ListView rows without the
    # much heavier Gio.ListStore + GtkColumnView factory machinery.
    affix $GTK, 'gtk_tree_view_new',                    []                                              => Pointer [Void];
    affix $GTK, 'gtk_tree_view_set_headers_visible',    [ Pointer [Void], Int ]                         => Void;
    affix $GTK, 'gtk_tree_view_set_model',              [ Pointer [Void], Pointer [Void] ]              => Void;
    affix $GTK, 'gtk_tree_view_append_column',          [ Pointer [Void], Pointer [Void] ]              => Int;
    affix $GTK, 'gtk_tree_view_get_n_columns',          [ Pointer [Void] ]                              => Int;
    affix $GTK, 'gtk_tree_view_get_column',             [ Pointer [Void], Int ]                         => Pointer [Void];
    affix $GTK, 'gtk_tree_view_remove_column',          [ Pointer [Void], Pointer [Void] ]              => Int;
    affix $GTK, 'gtk_tree_view_column_new',             []                                              => Pointer [Void];
    affix $GTK, 'gtk_tree_view_column_set_title',       [ Pointer [Void], String ]                      => Void;
    affix $GTK, 'gtk_tree_view_column_set_fixed_width', [ Pointer [Void], Int ]                         => Void;
    affix $GTK, 'gtk_tree_view_column_pack_start',      [ Pointer [Void], Pointer [Void], Int ]         => Void;
    affix $GTK, 'gtk_tree_view_column_add_attribute',   [ Pointer [Void], Pointer [Void], String, Int ] => Void;
    affix $GTK, 'gtk_cell_renderer_text_new',           []                                              => Pointer [Void];
    affix $GTK, 'gtk_cell_renderer_set_alignment',      [ Pointer [Void], Float, Float ]                => Void;

    # gtk_list_store_new/set are varargs. Every portable column is a string, so
    # pass a generous fixed run of G_TYPE_STRING values padded past the real
    # column count; GTK only reads the first n_columns of them.
    my $MAX_STORE_COLS = 16;
    my $VIRTUAL_PAGE   = 200;    # window of materialised virtual rows
    affix $GTK, 'gtk_list_store_new',    [ (Int) x ( 1 + $MAX_STORE_COLS ) ]                  => Pointer [Void];
    affix $GTK, 'gtk_list_store_append', [ Pointer [Void], Pointer [Void] ]                   => Void;
    affix $GTK, 'gtk_list_store_clear',  [ Pointer [Void] ]                                   => Void;
    affix $GTK, 'gtk_list_store_set',    [ Pointer [Void], Pointer [Void], Int, String, Int ] => Void;
    affix $GTK, 'gtk_tree_view_get_path_at_pos',
    [ Pointer [Void], Int, Int, Pointer [ Pointer [Void] ], Pointer [Void], Pointer [Int], Pointer [Int] ] => Int;
    affix $GTK, 'gtk_tree_view_convert_widget_to_bin_window_coords', [ Pointer [Void], Int, Int, Pointer [Int], Pointer [Int] ] => Void;
    affix $GTK, 'gtk_tree_path_get_indices',                         [ Pointer [Void] ]                                         => Pointer [Int];
    affix $GTK, 'gtk_tree_path_to_string',                           [ Pointer [Void] ]                                         => String;
    affix $GTK, 'gtk_tree_path_new_from_string',                     [String]                                                   => Pointer [Void];
    affix $GTK, 'gtk_tree_path_free',                                [ Pointer [Void] ]                                         => Void;
    affix $GTK, 'gtk_tree_view_get_selection',                       [ Pointer [Void] ]                                         => Pointer [Void];
    affix $GTK, 'gtk_tree_selection_set_mode',                       [ Pointer [Void], Int ]                                    => Void;

    # GtkTreeModel ** is an out parameter, so declare a pointer-to-pointer;
    # Affix rejects a Perl scalar ref for a plain void* slot.
    affix $GTK,  'gtk_tree_selection_get_selected',      [ Pointer [Void], Pointer [ Pointer [Void] ], Pointer [Void] ] => Int;
    affix $GTK,  'gtk_tree_selection_get_selected_rows', [ Pointer [Void], Pointer [Void] ]                             => Pointer [Void];
    affix $GTK,  'gtk_tree_selection_select_path',       [ Pointer [Void], Pointer [Void] ]                             => Void;
    affix $GTK,  'gtk_tree_selection_unselect_all',      [ Pointer [Void] ]                                             => Void;
    affix $GTK,  'gtk_tree_model_get_iter_from_string',  [ Pointer [Void], Pointer [Void], String ]                     => Int;
    affix $GTK,  'gtk_tree_view_set_grid_lines',         [ Pointer [Void], Int ]                                        => Void;
    affix $GTK,  'gtk_tree_view_set_headers_clickable',  [ Pointer [Void], Int ]                                        => Void;
    affix $GTK,  'gtk_tree_view_column_set_resizable',   [ Pointer [Void], Int ]                                        => Void;
    affix $GTK,  'gtk_cell_renderer_toggle_new',         []                                                             => Pointer [Void];
    affix $GTK,  'gtk_cell_renderer_progress_new',       []                                                             => Pointer [Void];
    affix $GLIB, 'g_list_length',                        [ Pointer [Void] ]                                             => UInt;
    affix $GLIB, 'g_list_nth_data',                      [ Pointer [Void], UInt ]                                       => Pointer [Void];
    affix $GLIB, 'g_list_free',                          [ Pointer [Void] ]                                             => Void;

    # ListView stores carry text columns plus typed helper columns for checkbox
    # state and numeric progress values. The varargs constructors are avoided in
    # favour of the *_newv forms, which take an explicit GType array; this keeps
    # the FFI signature fixed regardless of the number of portable columns.
    affix $GTK, [ 'gtk_list_store_newv', 'gtk_list_store_new_wide' ], [ Int, Pointer [UInt64] ]                            => Pointer [Void];
    affix $GTK, [ 'gtk_list_store_set', 'gtk_list_store_set_int' ],   [ Pointer [Void], Pointer [Void], Int, Int, Int ]    => Void;
    affix $GTK, [ 'gtk_tree_store_newv', 'gtk_tree_store_new_wide' ], [ Int, Pointer [UInt64] ]                            => Pointer [Void];
    affix $GTK, 'gtk_tree_store_clear',                               [ Pointer [Void] ]                                   => Void;
    affix $GTK, 'gtk_tree_store_append',                              [ Pointer [Void], Pointer [Void], Pointer [Void] ]   => Void;
    affix $GTK, 'gtk_tree_model_get_path',                            [ Pointer [Void], Pointer [Void] ]                   => Pointer [Void];
    affix $GTK, 'gtk_tree_store_set',                                 [ Pointer [Void], Pointer [Void], Int, String, Int ] => Void;
    affix $GTK, 'gtk_tree_view_expand_to_path',                       [ Pointer [Void], Pointer [Void] ]                   => Void;
    affix $GTK, 'gtk_tree_view_collapse_all',                         [ Pointer [Void] ]                                   => Void;
    affix $GTK, 'gtk_tree_view_expand_all',                           [ Pointer [Void] ]                                   => Void;

    # Text entry widgets (single-line and password). GTK4 exposes the editable
    # interface directly, so text access is backend-neutral in the driver.
    affix $GTK, 'gtk_entry_new',             []                         => Pointer [Void];
    affix $GTK, 'gtk_entry_set_max_length',  [ Pointer [Void], Int ]    => Void;
    affix $GTK, 'gtk_entry_set_visibility',  [ Pointer [Void], Int ]    => Void;
    affix $GTK, 'gtk_editable_set_text',     [ Pointer [Void], String ] => Void;
    affix $GTK, 'gtk_editable_get_text',     [ Pointer [Void] ]         => String;
    affix $GTK, 'gtk_editable_get_position', [ Pointer [Void] ]         => Int;
    affix $GTK, 'gtk_editable_set_position', [ Pointer [Void], Int ]    => Void;
    affix $GTK, 'gtk_editable_set_editable', [ Pointer [Void], Int ]    => Void;

    # Multi-line text view backed by a GtkTextBuffer.
    affix $GTK, 'gtk_text_view_new',              []                                                      => Pointer [Void];
    affix $GTK, 'gtk_text_view_get_buffer',       [ Pointer [Void] ]                                      => Pointer [Void];
    affix $GTK, 'gtk_text_buffer_set_text',       [ Pointer [Void], String, Int ]                         => Void;
    affix $GTK, 'gtk_text_buffer_get_start_iter', [ Pointer [Void], Pointer [Void] ]                      => Void;
    affix $GTK, 'gtk_text_buffer_get_end_iter',   [ Pointer [Void], Pointer [Void] ]                      => Void;
    affix $GTK, 'gtk_text_buffer_get_text',       [ Pointer [Void], Pointer [Void], Pointer [Void], Int ] => String;

    # Slider (GtkScale) and the GtkRange value API it inherits from.
    affix $GTK, 'gtk_scale_new_with_range', [ Int, Double, Double, Double ]    => Pointer [Void];
    affix $GTK, 'gtk_scale_set_digits',     [ Pointer [Void], Int ]            => Void;
    affix $GTK, 'gtk_range_set_value',      [ Pointer [Void], Double ]         => Void;
    affix $GTK, 'gtk_range_get_value',      [ Pointer [Void] ]                 => Double;
    affix $GTK, 'gtk_range_get_adjustment', [ Pointer [Void] ]                 => Pointer [Void];
    affix $GTK, 'gtk_adjustment_set_lower', [ Pointer [Void], Double ]         => Void;
    affix $GTK, 'gtk_adjustment_set_upper', [ Pointer [Void], Double ]         => Void;
    affix $GTK, 'gtk_range_set_increments', [ Pointer [Void], Double, Double ] => Void;

    # Check buttons double as checkboxes and (when grouped) radio buttons.
    # GTK4 removed GtkRadioButton; grouping check buttons is the replacement.
    affix $GTK, 'gtk_check_button_new_with_label', [String]                           => Pointer [Void];
    affix $GTK, 'gtk_check_button_set_label',      [ Pointer [Void], String ]         => Void;
    affix $GTK, 'gtk_check_button_get_label',      [ Pointer [Void] ]                 => String;
    affix $GTK, 'gtk_check_button_set_active',     [ Pointer [Void], Int ]            => Void;
    affix $GTK, 'gtk_check_button_get_active',     [ Pointer [Void] ]                 => Int;
    affix $GTK, 'gtk_check_button_set_group',      [ Pointer [Void], Pointer [Void] ] => Void;

    # Progress bars, group frames, combo boxes, tab strips and splitter handles.
    affix $GTK,  'gtk_progress_bar_new',                  []                                                               => Pointer [Void];
    affix $GTK,  'gtk_progress_bar_set_fraction',         [ Pointer [Void], Double ]                                       => Void;
    affix $GTK,  'gtk_progress_bar_get_fraction',         [ Pointer [Void] ]                                               => Double;
    affix $GTK,  'gtk_progress_bar_set_pulse_step',       [ Pointer [Void], Double ]                                       => Void;
    affix $GTK,  'gtk_progress_bar_pulse',                [ Pointer [Void] ]                                               => Void;
    affix $GLIB, 'g_timeout_add',                         [ UInt, Callback [ [ Pointer [Void] ] => Int ], Pointer [Void] ] => UInt;
    affix $GTK,  'gtk_frame_new',                         [String]                                                         => Pointer [Void];
    affix $GTK,  'gtk_frame_set_label',                   [ Pointer [Void], String ]                                       => Void;
    affix $GTK,  'gtk_combo_box_text_new',                []                                                               => Pointer [Void];
    affix $GTK,  'gtk_combo_box_text_new_with_entry',     []                                                               => Pointer [Void];
    affix $GTK,  'gtk_combo_box_text_append_text',        [ Pointer [Void], String ]                                       => Void;
    affix $GTK,  'gtk_combo_box_text_remove_all',         [ Pointer [Void] ]                                               => Void;
    affix $GTK,  'gtk_combo_box_text_get_active_text',    [ Pointer [Void] ]                                               => String;
    affix $GTK,  'gtk_combo_box_set_active',              [ Pointer [Void], Int ]                                          => Void;
    affix $GTK,  'gtk_combo_box_get_active',              [ Pointer [Void] ]                                               => Int;
    affix $GTK,  'gtk_combo_box_get_child',               [ Pointer [Void] ]                                               => Pointer [Void];
    affix $GTK,  'gtk_toggle_button_new_with_label',      [String]                                                         => Pointer [Void];
    affix $GTK,  'gtk_toggle_button_set_active',          [ Pointer [Void], Int ]                                          => Void;
    affix $GTK,  'gtk_toggle_button_get_active',          [ Pointer [Void] ]                                               => Int;
    affix $GTK,  'gtk_toggle_button_set_group',           [ Pointer [Void], Pointer [Void] ]                               => Void;
    affix $GTK,  'gtk_gesture_drag_new',                  []                                                               => Pointer [Void];
    affix $GOBJ, [ 'g_object_set', 'g_object_set_bool' ], [ Pointer [Void], String, Int, Pointer [Void] ]                  => Void;
    affix $GOBJ, [ 'g_object_set', 'g_object_set_str' ],  [ Pointer [Void], String, String, Pointer [Void] ]               => Void;
    affix $GOBJ, [ 'g_signal_connect_data', 'connect_close' ],
    [ Pointer [Void], String, Callback [ [ Pointer [Void], Pointer [Void] ] => Int ], Pointer [Void], Pointer [Void], Int ] => Size_t;
    affix $GOBJ, [ 'g_signal_connect_data', 'connect_void' ],
    [ Pointer [Void], String, Callback [ [ Pointer [Void], Pointer [Void] ] => Void ], Pointer [Void], Pointer [Void], Int ] => Size_t;
    affix $GOBJ, [ 'g_signal_connect_data', 'connect_motion' ],
    [ Pointer [Void], String, Callback [ [ Pointer [Void], Double, Double, Pointer [Void] ] => Void ], Pointer [Void], Pointer [Void], Int ] =>
        Size_t;
    affix $GOBJ, [ 'g_signal_connect_data', 'connect_click' ],
    [ Pointer [Void], String, Callback [ [ Pointer [Void], Int, Double, Double, Pointer [Void] ] => Void ], Pointer [Void], Pointer [Void], Int ] =>
        Size_t;
    affix $GOBJ, [ 'g_signal_connect_data', 'connect_drag' ],
    [ Pointer [Void], String, Callback [ [ Pointer [Void], Double, Double, Pointer [Void] ] => Void ], Pointer [Void], Pointer [Void], Int ] =>
        Size_t;
    affix $GOBJ, [ 'g_signal_connect_data', 'connect_edited' ],
    [ Pointer [Void], String, Callback [ [ Pointer [Void], String, String, Pointer [Void] ] => Void ], Pointer [Void], Pointer [Void], Int ] =>
        Size_t;

    # GtkCellRendererToggle::toggled passes the row path string as its second
    # argument, so it needs its own three-argument callback signature.
    affix $GOBJ, [ 'g_signal_connect_data', 'connect_cell_toggled' ],
    [ Pointer [Void], String, Callback [ [ Pointer [Void], String, Pointer [Void] ] => Void ], Pointer [Void], Pointer [Void], Int ] => Size_t;
    affix $GOBJ, [ 'g_signal_connect_data', 'connect_tree_row' ],
    [   Pointer [Void],
        String,
        Callback [ [ Pointer [Void], Pointer [Void], Pointer [Void], Pointer [Void] ] => Void ],
        Pointer [Void],
        Pointer [Void], Int
    ] => Size_t;
    affix $GLIB, 'g_main_context_default',   []                      => Pointer [Void];
    affix $GLIB, 'g_main_context_iteration', [ Pointer [Void], Int ] => Int;

    # Native dialogs. GTK4 replaced GtkDialog/GtkFileChooser with the async
    # GtkAlertDialog/GtkFileDialog API. The driver presents them through the
    # existing GMainContext pump and waits on a Parataxis Future so the Cmd
    # runner's call stays synchronous, mirroring the Win32 driver's contract.
    affix $GTK, 'gtk_alert_dialog_new',                [String] => Pointer [Void];
    affix $GTK, 'gtk_alert_dialog_set_message',        [ Pointer [Void], String ]     => Void;
    affix $GTK, 'gtk_alert_dialog_set_detail',         [ Pointer [Void], String ]     => Void;
    affix $GTK, 'gtk_alert_dialog_set_buttons',        [ Pointer [Void], StringList ] => Void;
    affix $GTK, 'gtk_alert_dialog_set_default_button', [ Pointer [Void], Int ]        => Void;
    affix $GTK, 'gtk_alert_dialog_set_cancel_button',  [ Pointer [Void], Int ]        => Void;
    affix $GTK, 'gtk_alert_dialog_choose',
    [ Pointer [Void], Pointer [Void], Pointer [Void], Callback [ [ Pointer [Void], Pointer [Void], Pointer [Void] ] => Void ], Pointer [Void] ] =>
        Void;
    affix $GTK, 'gtk_alert_dialog_choose_finish',   [ Pointer [Void], Pointer [Void], Pointer [Void] ] => Int;
    affix $GTK, 'gtk_file_dialog_new',              []                                                 => Pointer [Void];
    affix $GTK, 'gtk_file_dialog_set_title',        [ Pointer [Void], String ]                         => Void;
    affix $GTK, 'gtk_file_dialog_set_initial_name', [ Pointer [Void], String ]                         => Void;
    affix $GTK, 'gtk_file_dialog_open',
    [ Pointer [Void], Pointer [Void], Pointer [Void], Callback [ [ Pointer [Void], Pointer [Void], Pointer [Void] ] => Void ], Pointer [Void] ] =>
        Void;
    affix $GTK, 'gtk_file_dialog_open_finish', [ Pointer [Void], Pointer [Void], Pointer [Void] ] => Pointer [Void];
    affix $GTK, 'gtk_file_dialog_save',
    [ Pointer [Void], Pointer [Void], Pointer [Void], Callback [ [ Pointer [Void], Pointer [Void], Pointer [Void] ] => Void ], Pointer [Void] ] =>
        Void;
    affix $GTK,              'gtk_file_dialog_save_finish', [ Pointer [Void], Pointer [Void], Pointer [Void] ] => Pointer [Void];
    affix $GOBJ,             'g_object_unref',              [ Pointer [Void] ]                                 => Void;
    affix 'libgio-2.0.so.0', 'g_file_get_path',             [ Pointer [Void] ]                                 => String;

    # Native menu bar via GtkPopoverMenuBar backed by a GMenu model. Each
    # actionable item is registered as a GSimpleAction on the toplevel window;
    # the activate signal dispatches through the same channel as other widgets.
    affix $GTK, 'gtk_popover_menu_bar_new_from_model', [ Pointer [Void] ] => Pointer [Void];
    my $GIO = 'libgio-2.0.so.0';
    affix $GIO, 'g_menu_new',                     []                                         => Pointer [Void];
    affix $GIO, 'g_menu_append',                  [ Pointer [Void], String, String ]         => Void;
    affix $GIO, 'g_menu_append_submenu',          [ Pointer [Void], String, Pointer [Void] ] => Void;
    affix $GIO, 'g_menu_append_section',          [ Pointer [Void], String, Pointer [Void] ] => Void;
    affix $GIO, 'g_simple_action_new',            [ String, Pointer [Void] ]                 => Pointer [Void];
    affix $GIO, 'g_simple_action_group_new',      []                                         => Pointer [Void];
    affix $GTK, 'gtk_widget_insert_action_group', [ Pointer [Void], String, Pointer [Void] ] => Void;
    affix $GIO, 'g_action_map_add_action',        [ Pointer [Void], Pointer [Void] ]         => Void;
    affix $GOBJ, [ 'g_signal_connect_data', 'connect_action' ],
    [ Pointer [Void], String, Callback [ [ Pointer [Void], Pointer [Void], Pointer [Void] ] => Void ], Pointer [Void], Pointer [Void], Int ] =>
        Size_t;

    method capabilities () {
        return { %{ Uji::Driver::base_capabilities() }, %CAPABILITIES };
    }

    method _ensure_gtk () {
        return if $gtk_ready;
        my $ok = gtk_init_check( undef, undef );
        die 'GTK4 initialization failed' unless $ok;
        $context   = g_main_context_default();
        $gtk_ready = 1;
    }

    method init ($app_channel) {
        $self->_ensure_gtk;
        $channel = $app_channel;

        # GTK does not animate an indeterminate GtkProgressBar by itself: the
        # application has to call gtk_progress_bar_pulse() on a timer. Own that
        # timer in the driver so marquees keep moving even when the App fiber
        # scheduler is busy or absent.
        if ( !$pulse_source ) {
            $pulse_callback = sub ($data) {
                for my $rec ( values %$registry ) {
                    next unless $rec->{kind} eq 'progress_bar' && $rec->{widget};
                    my $node = $rec->{node} or next;
                    if ( $node->can('indeterminate') && $node->indeterminate ) {
                        gtk_progress_bar_pulse( $rec->{widget} );
                        $pulse_count++;
                    }
                }
                return 1;    # keep the GLib source alive
            };
            $pulse_source = g_timeout_add( 40, $pulse_callback, undef );
        }
        return $self;
    }
    method _widget_key          ($widget) { return Affix::address($widget) }
    method _get_registry_record ($id)     { $registry->{$id} }

    method _register_widget ( $node, $widget, $surface_id, $kind = undef ) {
        my $rec
            = { node => $node, widget => $widget, surface => $surface_id, kind => $kind // $node->type, scroll_id => $mount_context->{scroll_id} };
        $registry->{ $node->id } = $rec;
        $by_widget->{ $self->_widget_key($widget) } = $node->id if $widget;
        return $rec;
    }

    method _surface_id_for ($node_id) {
        my $rec = $registry->{$node_id} or return undef;
        return $rec->{surface}  if defined $rec->{surface};
        return $rec->{node}->id if $rec->{node} && $rec->{node}->type eq 'window';
        return undef;
    }

    method _surface_widget ($surface_id) {
        my $s = $surfaces->{$surface_id} or return undef;
        return $s->{widget};
    }

    method _fixed ($surface_id) {
        my $s = $surfaces->{$surface_id} or return undef;
        return $s->{fixed};
    }

    # Children of a scroll_view are laid out in viewport-relative coordinates,
    # so they live in that view's private GtkFixed rather than the surface one.
    method _fixed_for ( $surface_id, $context = {} ) {
        my $scroll_id = $context->{scroll_id};
        if ( defined $scroll_id ) {
            my $rec = $registry->{$scroll_id};
            return $rec->{inner_fixed} if $rec && $rec->{inner_fixed};
        }
        return $self->_fixed($surface_id);
    }

    method _client_widget ($surface_id) {
        my $s = $surfaces->{$surface_id} or return undef;
        return $s->{scroll} // $s->{fixed};
    }

    method _widget_position ($id) {
        my $rec = $registry->{$id} or return undef;
        return undef unless $rec->{widget};
        my $fixed = $self->_fixed( $rec->{surface} ) or return undef;
        my ( $x, $y ) = ( 0.0, 0.0 );
        gtk_fixed_get_child_position( $fixed, $rec->{widget}, \$x, \$y );
        return ( $x, $y );
    }

    method _attach ( $node, $widget, $surface_id, $context = {} ) {
        my $fixed = $self->_fixed_for( $surface_id, $context ) or return;
        gtk_fixed_put( $fixed, $widget, ( $node->bx // 0 ) + 0.0, ( $node->by // 0 ) + 0.0 );
        my $w = int( $node->bw // 0 );
        my $h = int( $node->bh // 0 );
        gtk_widget_set_size_request( $widget, $w, $h ) if $w > 0 || $h > 0;
    }

    method _attach_bar ( $node, $widget, $surface_id, $context = {} ) {
        my $fixed = $self->_fixed_for( $surface_id, $context ) or return;
        gtk_fixed_put( $fixed, $widget, ( $node->bar_bx // $node->bx // 0 ) + 0.0, ( $node->bar_by // $node->by // 0 ) + 0.0 );
        my $w = int( $node->bar_bw // 6 );
        my $h = int( $node->bar_bh // 6 );
        gtk_widget_set_size_request( $widget, $w, $h ) if $w > 0 || $h > 0;
    }

    method _attach_virtual_scrollbar ( $node, $widget, $surface_id, $context = {} ) {
        my $fixed = $self->_fixed_for( $surface_id, $context ) or return;
        gtk_fixed_put( $fixed, $widget, ( ( $node->bx // 0 ) + ( $node->bw // 0 ) - 16 ) + 0.0, ( $node->by // 0 ) + 0.0 );
        gtk_widget_set_size_request( $widget, 16, int( $node->bh // 0 ) );
    }

    method _requested_size ($vtree) {
        my ( $w, $h );
        if ( $vtree->child ) {
            my $layout = Uji::Layout->new( driver => $self );
            my ( $iw, $ih ) = $layout->_intrinsic( $vtree->child );
            $w = $vtree->w || ( $iw < 360 ? 360 : $iw );
            $h = $vtree->h || ( $ih < 220 ? 220 : $ih );
            $w = $iw           if $iw > $w;    # grow past an explicit size when content overflows
            $h = $ih           if $ih > $h;
            $w = $vtree->min_w if $vtree->min_w && $w < $vtree->min_w;
            $h = $vtree->min_h if $vtree->min_h && $h < $vtree->min_h;
            $w = $vtree->max_w if $vtree->max_w && $w > $vtree->max_w;
            $h = $vtree->max_h if $vtree->max_h && $h > $vtree->max_h;
        }
        else {
            $w = int( $vtree->bw || $vtree->w || 360 );
            $h = int( $vtree->bh || $vtree->h || 400 );
        }
        return ( int $w, int $h );
    }

    method mount ($vtree) {
        $self->_ensure_gtk;
        my $id = $vtree->id;
        my ( $w, $h ) = $self->_requested_size($vtree);
        my $win = gtk_window_new(0);
        gtk_window_set_title( $win, '' . ( $vtree->title // '' ) );
        gtk_window_set_default_size( $win, $w, $h );
        gtk_window_set_resizable( $win, $vtree->resizable ? 1 : 0 );
        gtk_window_maximize($win) if $vtree->maximized;
        gtk_window_minimize($win) if $vtree->minimized;

        # Host the absolute-positioned GtkFixed inside a GtkScrolledWindow with
        # ALWAYS policy but hidden scrollbars. GtkFixed propagates each child's
        # position + minimum size to the toplevel's minimum requisition, so a
        # right-aligned or flex child would make the window grow on every
        # relayout that hands it a little more space -- a runaway feedback loop.
        # ALWAYS policy makes the viewport size independent of its content, and
        # hiding both scrollbars removes them from allocation entirely (GTK4's
        # NEVER policy would let the content determine the size and bring the
        # growth loop back).
        my $scroll = gtk_scrolled_window_new( undef, undef );
        gtk_scrolled_window_set_policy( $scroll, 0, 0 );    # GTK_POLICY_ALWAYS
        gtk_widget_set_visible( gtk_scrolled_window_get_hscrollbar($scroll), 0 );
        gtk_widget_set_visible( gtk_scrolled_window_get_vscrollbar($scroll), 0 );
        my $fixed = gtk_fixed_new();
        gtk_scrolled_window_set_child( $scroll, $fixed );

        # A vertical Box hosts an optional native menu bar above the scrolled
        # content. _client_size() still measures the scrolled window, so the
        # layout sees only the area below the menu bar.
        my $box = gtk_box_new( 1, 0 );    # GTK_ORIENTATION_VERTICAL
        gtk_widget_set_hexpand( $scroll, 1 );
        gtk_widget_set_vexpand( $scroll, 1 );
        gtk_box_append( $box, $scroll );
        gtk_window_set_child( $win, $box );
        my $self_ref = $self;
        my $close_cb = sub ( $widget, $data ) {
            my $allowed = $self_ref->_handle_close_request($id);
            if ($allowed) {
                $self_ref->_forget_surface( $id, 1 );
                return 0;    # FALSE lets GTK destroy the window
            }
            return 1;        # TRUE cancels the close
        };
        $surfaces->{$id} = { widget => $win, box => $box, scroll => $scroll, fixed => $fixed, node => $vtree, callbacks => [$close_cb] };
        connect_close( $win, 'close-request', $close_cb, undef, undef, 0 );
        $main_window //= $win;
        $self->_register_widget( $vtree, $win, $id, 'window' );
        $by_widget->{ $self->_widget_key($win) } = $id;
        $vtree->set_bounds( 0, 0, $w, $h );
        $self->_mount_menu_bar($id);
        gtk_widget_show($win);
        my ( $cw, $ch ) = ( gtk_widget_get_width($win), gtk_widget_get_height($win) );

        if ( $cw > 0 && $ch > 0 ) {
            $vtree->set_bounds( 0, 0, $cw, $ch );
            $last_size->{$id} = { w => $cw, h => $ch };
        }
        else {
            $last_size->{$id} = { w => $w, h => $h };
        }
        $last_active->{$id} = 0;
        return 1;
    }

    method unmount ($vtree) {
        my $id = $vtree->id;
        my $s  = $surfaces->{$id} or return 1;
        gtk_window_destroy( $s->{widget} ) if $s->{widget};
        $self->_forget_surface($id);
        return 1;
    }

    method _forget_surface ( $id, $emit_quit = 0 ) {
        return 1 unless delete $surfaces->{$id};
        for my $key ( keys %$registry ) {
            my $rec = $registry->{$key};
            next unless defined $rec->{surface} && $rec->{surface} eq $id;
            delete $by_widget->{ $self->_widget_key( $rec->{widget} ) } if $rec->{widget};
            delete $registry->{$key};
        }
        delete $registry->{$id};
        delete $last_size->{$id};
        delete $last_active->{$id};
        delete $menu_action_callbacks->{$id};
        $main_window = undef unless %$surfaces;
        $channel->put( { type => 'QUIT' } ) if $emit_quit && !%$surfaces && $channel;
        return 1;
    }
    method _is_mounted () { %$surfaces ? 1 : 0 }

    method mount_widget ( $vnode, $parent_node_id = undef ) {
        my $surface_id = $self->_surface_id_for($parent_node_id);
        $surface_id //= ( keys %$surfaces )[0];
        return 1 unless defined $surface_id;
        my $context = {};
        if ( defined $parent_node_id ) {
            my $prec = $registry->{$parent_node_id};
            if ($prec) {
                $context->{scroll_id} = $prec->{inner_fixed} ? $parent_node_id : $prec->{scroll_id}
                    if $prec->{inner_fixed} || defined $prec->{scroll_id};
                $context->{radio_leader} = $prec->{widget} if ( $prec->{kind} // '' ) eq 'radio' && $prec->{widget};
            }
        }
        $self->_mount_node( $vnode, $surface_id, $context );
        return 1;
    }

    method mount_children ($vtree) {
        my $id = $vtree->id;
        $self->_mount_node( $vtree->child, $id ) if $vtree->child;
        return 1;
    }

    # Build a native GTK menu bar from the portable MenuBar descriptor and
    # register each actionable leaf as a GSimpleAction on the toplevel window.
    method _mount_menu_bar ($id) {
        my $s    = $surfaces->{$id} or return;
        my $box  = $s->{box}        or return;
        my $win  = $s->{widget}     or return;
        my $node = $s->{node};
        if ( my $old = $s->{menu_bar} ) {

            # gtk_box_remove drops the box's reference; the widget is destroyed
            # unless something else holds it, so do not unref it here.
            gtk_box_remove( $box, $old->{widget} ) if $old->{widget};
        }
        $s->{menu_bar} = undef;
        $menu_action_callbacks->{$id} = [];
        my $mb = $node && $node->can('menu_bar') ? $node->menu_bar : undef;
        return unless $mb && @{ $mb->items // [] };
        my @callbacks;
        my $menu  = g_menu_new();
        my $group = g_simple_action_group_new();
        $self->_build_gmenu( $menu, $group, $mb->items, $id, $mb, \@callbacks );

        # A plain GtkWindow has no GActionMap; insert a simple action group
        # under the "uji" prefix so menu items can address "uji.actN" actions.
        gtk_widget_insert_action_group( $win, 'uji', $group );
        g_object_unref($group);
        my $bar = gtk_popover_menu_bar_new_from_model($menu);
        gtk_box_prepend( $box, $bar );
        g_object_unref($menu);
        $s->{menu_bar} = { widget => $bar, callbacks => \@callbacks };
        $menu_action_callbacks->{$id} = \@callbacks;
        my $wrec = $registry->{$id};
        $wrec->{menu_bar} = $s->{menu_bar} if $wrec;
    }

    method _build_gmenu ( $menu, $group, $items, $surface_id, $mb, $callbacks ) {
        my $sep_section;
        for my $it (@$items) {
            if ( $it->{separator} ) {

                # GMenu renders a section boundary as a visual separator.
                $sep_section //= g_menu_new();
                next;
            }
            if ($sep_section) {
                g_menu_append_section( $menu, undef, $sep_section );
                g_object_unref($sep_section);
                undef $sep_section;
            }
            my $label = '' . ( $it->{label} // '' );
            if ( $it->{children} && @{ $it->{children} } ) {
                my $sub = g_menu_new();
                $self->_build_gmenu( $sub, $group, $it->{children}, $surface_id, $mb, $callbacks );
                g_menu_append_submenu( $menu, $label, $sub );
                g_object_unref($sub);
                next;
            }
            my $n      = $menu_action_counter++;
            my $action = "uji.act$n";
            g_menu_append( $menu, $label, $action );
            my $gaction = g_simple_action_new( "act$n", undef );
            my $cb      = sub ( $act, $param, $data ) {
                my $choice;
                if ( ref $it->{on_click} eq 'HASH' ) {
                    $choice = $it->{on_click};
                }
                elsif ( ref $it->{on_click} eq 'CODE' ) {
                    my $msg = eval { $it->{on_click}->( $it->{id} // $label ) };
                    warn "menu action failed: $@" if $@;
                    $choice = $msg                if defined $msg;
                }
                if ( !$choice && $mb && $mb->can('on_click') && $mb->on_click ) {
                    $choice = eval { $mb->on_click->( $it->{id} // $label ) };
                }
                $channel->put($choice) if $channel && $choice;
            };
            push @$callbacks, $cb;
            connect_action( $gaction, 'activate', $cb, undef, undef, 0 );
            g_action_map_add_action( $group, $gaction );
            g_object_unref($gaction);
        }
        g_menu_append_section( $menu, undef, $sep_section ) if $sep_section;
        g_object_unref($sep_section)                        if $sep_section;
    }

    # Mount children into the same coordinate space as their parent. Structural
    # containers share the surface fixed; scroll_view installs a private fixed.
    method _mount_descendants ( $node, $surface_id, $context = {} ) {
        my @children = @{ $node->children // [] };
        if ( !@children && $node->can('child') && $node->child ) {
            @children = ( $node->child );
        }
        $self->_mount_node( $_, $surface_id, $context ) for @children;
    }

    method _progress_fraction ($node) {
        my $min  = 0 + ( $node->min // 0 );
        my $max  = 0 + ( $node->max // 100 );
        my $span = $max - $min;
        return 0 if $span <= 0;
        my $fraction = ( 0 + ( $node->value // $min ) - $min ) / $span;
        $fraction = 0 if $fraction < 0;
        $fraction = 1 if $fraction > 1;
        return $fraction;
    }

    # Adwaita controls reserve more internal padding than the portable defaults.
    method control_chrome ($type) {
        return ( 32, 14, 30 ) if $type eq 'button';
        return ( 30, 6,  24 ) if $type eq 'checkbox'      || $type eq 'radio';
        return ( 44, 12, 0 )  if $type eq 'toggle_switch' || $type eq 'toggle_button';
        return $self->Uji::Driver::control_chrome($type);
    }

    method _combo_options ($node) {
        my @options;
        for my $opt ( @{ $node->options // [] } ) {
            if ( ref $opt eq 'HASH' ) {
                my $value = exists $opt->{value} ? $opt->{value} : $opt->{label};
                push @options, { value => $value, label => ( $opt->{label} // $value // '' ) };
            }
            else {
                push @options, { value => $opt, label => '' . ( $opt // '' ) };
            }
        }
        return \@options;
    }

    method _dispatch_callback ( $id, $name, @args ) {
        my $rec  = $registry->{$id} or return;
        my $node = $rec->{node};
        my $cb   = $node && $node->can($name) ? $node->$name : undef;
        return unless $cb;
        my $action = eval { $cb->(@args) };
        warn "$name for $id failed: $@" if $@;
        $channel->put($action)          if $channel && defined $action;
    }

    method _mount_node ( $node, $surface_id, $context = {} ) {
        return unless $node;
        $mount_context = $context;
        my $type = $node->type;
        if ( $type eq 'button' ) {
            my $id     = $node->id;
            my $button = gtk_button_new_with_label( '' . ( $node->label // '' ) );
            gtk_widget_set_sensitive( $button, $node->enabled ? 1 : 0 );
            gtk_widget_set_visible( $button, $node->visible   ? 1 : 0 );
            gtk_widget_set_tooltip_text( $button, $node->tooltip ) if defined $node->tooltip;
            my $self_ref   = $self;
            my $clicked_cb = sub ( $widget, $data ) { $self_ref->_on_button_click($id) };
            connect_void( $button, 'clicked', $clicked_cb, undef, undef, 0 );
            $self->_attach( $node, $button, $surface_id, $context );
            my $rec = $self->_register_widget( $node, $button, $surface_id, 'button' );
            $rec->{callbacks} = [$clicked_cb];
            $self->_attach_context_menu( $rec, $button );
            return;
        }
        if ( $type eq 'text' || $type eq 'status_text' ) {
            my $label = gtk_label_new( '' . ( $node->label // '' ) );

            # The layout assigns an explicit size and the scrolled window uses
            # GTK_POLICY_ALWAYS with hidden bars, so a label's natural size does
            # not drive the toplevel minimum. Avoid ellipsizing here: it truncates
            # labels that fit because GTK/Cairo metrics can differ slightly. Long
            # text that exceeds its allocation is simply clipped.
            my $align = $node->can('align') ? ( $node->align // 'left' ) : 'left';
            gtk_label_set_xalign( $label, $align eq 'center' ? 0.5 : $align eq 'right' ? 1.0 : 0.0 );
            gtk_label_set_yalign( $label, 0.0 );
            gtk_widget_set_visible( $label, $node->visible ? 1 : 0 );
            gtk_widget_set_tooltip_text( $label, $node->tooltip ) if defined $node->tooltip;
            $self->_attach( $node, $label, $surface_id, $context );
            $self->_register_widget( $node, $label, $surface_id, 'text' );
            return;
        }

        # Single-line text inputs and password fields share the GtkEditable API.
        if ( $type eq 'text_input' || $type eq 'password' ) {
            my $id    = $node->id;
            my $entry = gtk_entry_new();
            gtk_entry_set_visibility( $entry, 0 )                if $type eq 'password';
            gtk_entry_set_max_length( $entry, $node->maxlength ) if $node->maxlength;
            gtk_editable_set_editable( $entry, $node->readonly ? 0 : 1 );
            gtk_editable_set_text( $entry, '' . ( $node->value // '' ) );
            gtk_widget_set_sensitive( $entry, $node->enabled ? 1 : 0 );
            gtk_widget_set_visible( $entry, $node->visible   ? 1 : 0 );
            gtk_widget_set_tooltip_text( $entry, $node->tooltip ) if defined $node->tooltip;
            $self->_attach( $node, $entry, $surface_id, $context );
            my $self_ref   = $self;
            my $changed_cb = sub ( $widget, $data ) {
                return if $self_ref->_suppressed;
                $self_ref->_dispatch_input( $id, 'on_input', gtk_editable_get_text($widget) );
            };
            connect_void( $entry, 'changed', $changed_cb, undef, undef, 0 );
            my $rec = $self->_register_widget( $node, $entry, $surface_id, $type );
            $rec->{callbacks} = [$changed_cb];
            gtk_widget_grab_focus($entry) if $node->focused;
            return;
        }

        # Multi-line editable text backed by a GtkTextBuffer.
        if ( $type eq 'multiline_text' ) {
            my $id     = $node->id;
            my $view   = gtk_text_view_new();
            my $buffer = gtk_text_view_get_buffer($view);
            gtk_text_buffer_set_text( $buffer, '' . ( $node->value // '' ), -1 );
            gtk_widget_set_sensitive( $view, $node->enabled ? 1 : 0 );
            gtk_widget_set_visible( $view, $node->visible   ? 1 : 0 );
            gtk_widget_set_tooltip_text( $view, $node->tooltip ) if defined $node->tooltip;
            $self->_attach( $node, $view, $surface_id, $context );
            my $self_ref   = $self;
            my $changed_cb = sub ( $widget, $data ) {
                return if $self_ref->_suppressed;
                $self_ref->_dispatch_input( $id, 'on_input', $self_ref->_buffer_text($buffer) );
            };
            connect_void( $buffer, 'changed', $changed_cb, undef, undef, 0 );
            my $rec = $self->_register_widget( $node, $view, $surface_id, $type );
            $rec->{buffer}    = $buffer;
            $rec->{callbacks} = [$changed_cb];
            gtk_widget_grab_focus($view) if $node->focused;
            return;
        }

        # Slider: GtkScale exposes the GtkRange value API. The portable model
        # uses integer values, so digits are fixed at zero and stepping is 1.
        if ( $type eq 'slider' ) {
            my $id    = $node->id;
            my $scale = gtk_scale_new_with_range( 0, 0 + ( $node->min // 0 ), 0 + ( $node->max // 100 ), 1.0 );
            gtk_scale_set_digits( $scale, 0 );
            my $step = 0 + ( $node->step // 1 );
            $step = 1 if $step < 1;
            gtk_range_set_increments( $scale, $step, $step );
            gtk_range_set_value( $scale, 0 + ( $node->value // 0 ) );
            gtk_widget_set_sensitive( $scale, $node->enabled ? 1 : 0 );
            gtk_widget_set_visible( $scale, $node->visible   ? 1 : 0 );
            gtk_widget_set_tooltip_text( $scale, $node->tooltip ) if defined $node->tooltip;
            $self->_attach( $node, $scale, $surface_id, $context );
            my $self_ref   = $self;
            my $changed_cb = sub ( $widget, $data ) {
                return if $self_ref->_suppressed;
                my $value = int gtk_range_get_value($widget);
                $self_ref->_dispatch_input( $id, 'on_change', $value );
            };
            connect_void( $scale, 'value-changed', $changed_cb, undef, undef, 0 );
            my $rec = $self->_register_widget( $node, $scale, $surface_id, $type );
            $rec->{callbacks} = [$changed_cb];
            return;
        }

        # Checkbox and toggle switch are both check buttons in GTK4.
        if ( $type eq 'checkbox' || $type eq 'toggle_switch' ) {
            my $id    = $node->id;
            my $check = gtk_check_button_new_with_label( '' . ( $node->label // '' ) );
            gtk_check_button_set_active( $check, $node->checked ? 1 : 0 );
            gtk_widget_set_sensitive( $check, $node->enabled    ? 1 : 0 );
            gtk_widget_set_visible( $check, $node->visible      ? 1 : 0 );
            gtk_widget_set_tooltip_text( $check, $node->tooltip ) if defined $node->tooltip;
            $self->_attach( $node, $check, $surface_id, $context );
            my $self_ref   = $self;
            my $toggled_cb = sub ( $widget, $data ) {
                return if $self_ref->_suppressed;
                $self_ref->_dispatch_input( $id, 'on_toggle', gtk_check_button_get_active($widget) ? 1 : 0 );
            };
            connect_void( $check, 'toggled', $toggled_cb, undef, undef, 0 );
            my $rec = $self->_register_widget( $node, $check, $surface_id, $type );
            $rec->{callbacks} = [$toggled_cb];
            return;
        }

        # Radio group: GTK4 removed GtkRadioButton, so the children are check
        # buttons tied together with gtk_check_button_set_group. The group node
        # itself is structural; it only carries the selected value for patches.
        if ( $type eq 'radio_group' ) {
            $self->_register_widget( $node, undef, $surface_id, $type );
            my $leader;
            for my $child ( @{ $node->children // [] } ) {
                $self->_mount_node( $child, $surface_id, { %$context, radio_leader => $leader } );
                my $crec = $registry->{ $child->id };
                $leader = $crec->{widget} if $crec && $crec->{widget};
            }
            return;
        }
        if ( $type eq 'radio' ) {
            my $id     = $node->id;
            my $leader = $context->{radio_leader};
            my $radio  = gtk_check_button_new_with_label( '' . ( $node->label // '' ) );
            gtk_check_button_set_group( $radio, $leader ) if $leader;
            $suppress_events = 1;
            gtk_check_button_set_active( $radio, $node->selected ? 1 : 0 );
            $suppress_events = 0;
            gtk_widget_set_sensitive( $radio, $node->enabled ? 1 : 0 );
            gtk_widget_set_visible( $radio, $node->visible   ? 1 : 0 );
            gtk_widget_set_tooltip_text( $radio, $node->tooltip ) if defined $node->tooltip;
            $self->_attach( $node, $radio, $surface_id, $context );
            my $self_ref   = $self;
            my $toggled_cb = sub ( $widget, $data ) {
                return if $self_ref->_suppressed;
                return unless gtk_check_button_get_active($widget);    # group emits for the outgoing button too
                $self_ref->_dispatch_input( $id, 'on_select', $node->value );
            };
            connect_void( $radio, 'toggled', $toggled_cb, undef, undef, 0 );
            my $rec = $self->_register_widget( $node, $radio, $surface_id, $type );
            $rec->{callbacks} = [$toggled_cb];
            return;
        }
        if ( $type eq 'progress_bar' ) {
            my $bar = gtk_progress_bar_new();
            gtk_progress_bar_set_pulse_step( $bar, 0.05 );
            if ( $node->indeterminate ) {
                gtk_progress_bar_pulse($bar);
            }
            else {
                gtk_progress_bar_set_fraction( $bar, $self->_progress_fraction($node) );
            }
            gtk_widget_set_visible( $bar, $node->visible ? 1 : 0 );
            gtk_widget_set_tooltip_text( $bar, $node->tooltip ) if defined $node->tooltip;
            $self->_attach( $node, $bar, $surface_id, $context );
            $self->_register_widget( $node, $bar, $surface_id, 'progress_bar' );
            return;
        }
        if ( $type eq 'combo_box' ) {
            my $id      = $node->id;
            my $options = $self->_combo_options($node);
            my $combo   = $node->editable ? gtk_combo_box_text_new_with_entry() : gtk_combo_box_text_new();
            for my $opt (@$options) {
                gtk_combo_box_text_append_text( $combo, '' . $opt->{label} );
            }

            # Match Win32: apply the model's initial selection at mount. Leaving
            # GtkComboBoxText at active=-1 makes its popup/keyboard navigation
            # start from an unselected state and skip options.
            $suppress_events = 1;
            for my $i ( 0 .. $#$options ) {
                if ( ( '' . $options->[$i]{value} ) eq ( '' . ( $node->value // '' ) ) ) {
                    gtk_combo_box_set_active( $combo, $i );
                    last;
                }
            }
            $suppress_events = 0;
            my $self_ref   = $self;
            my $changed_cb = sub ( $widget, $data ) {
                return if $self_ref->_suppressed;
                my $index = gtk_combo_box_get_active($widget);
                if ( $index >= 0 && $index < @$options ) {
                    $self_ref->_dispatch_input( $id, 'on_select', $options->[$index]{value} );
                }
                if ( $node->editable ) {
                    my $child = gtk_combo_box_get_child($widget);
                    my $text  = $child ? gtk_editable_get_text($child) : gtk_combo_box_text_get_active_text($widget);
                    $self_ref->_dispatch_input( $id, 'on_input', $text // '' );
                }
            };
            connect_void( $combo, 'changed', $changed_cb, undef, undef, 0 );
            gtk_widget_set_sensitive( $combo, $node->enabled ? 1 : 0 );
            gtk_widget_set_visible( $combo, $node->visible   ? 1 : 0 );
            $self->_attach( $node, $combo, $surface_id, $context );
            my $rec = $self->_register_widget( $node, $combo, $surface_id, 'combo_box' );
            $rec->{callbacks} = [$changed_cb];
            return;
        }
        if ( $type eq 'group_box' ) {
            my $frame = gtk_frame_new( '' . ( $node->label // '' ) );
            gtk_widget_set_visible( $frame, $node->visible ? 1 : 0 );
            $self->_attach( $node, $frame, $surface_id, $context );
            $self->_register_widget( $node, $frame, $surface_id, 'group_box' );
            $self->_mount_descendants( $node, $surface_id, $context );
            return;
        }
        if ( $type eq 'split_view' ) {
            my $id   = $node->id;
            my $vert = ( $node->orientation // 'horizontal' ) eq 'vertical';
            my $bar  = gtk_separator_new( $vert ? 0 : 1 );
            gtk_widget_set_visible( $bar, 1 );
            gtk_widget_set_tooltip_text( $bar, 'Drag to resize panes' );
            $self->_attach_bar( $node, $bar, $surface_id, $context );
            my $drag     = gtk_gesture_drag_new();
            my $self_ref = $self;

            # drag-update reports the cumulative offset from drag-begin, not an
            # incremental delta. Capture the bar's starting edge once so repeated
            # updates move toward the cursor instead of compounding into a clamp.
            my $begin_cb = sub ( $gesture, $sx, $sy, $data ) {
                my $rec      = $registry->{$id} or return;
                my $node_now = $rec->{node};
                $rec->{drag_start} = $vert ? ( $node_now->bar_by // 0 ) : ( $node_now->bar_bx // 0 );
            };
            my $drag_cb = sub ( $gesture, $dx, $dy, $data ) {
                my $rec      = $registry->{$id} or return;
                my $node_now = $rec->{node};
                my $total    = $vert ? ( $node_now->bh // 0 ) : ( $node_now->bw // 0 );
                my $thick    = $node_now->splitter_size // 6;
                my $avail    = $total - $thick;
                return if $avail <= 0;
                my $start = $rec->{drag_start};
                $start = $vert ? ( $node_now->bar_by // 0 ) : ( $node_now->bar_bx // 0 ) unless defined $start;
                my $delta  = $vert ? $dy : $dx;
                my $new_px = $start + $delta;
                my $min1   = $node_now->min_first  // 40;
                my $min2   = $node_now->min_second // 40;
                $new_px = $min1          if $new_px < $min1;
                $new_px = $avail - $min2 if $new_px > $avail - $min2;
                $new_px = 0              if $new_px < 0;
                my $ratio = $new_px / $avail;
                $ratio = 0 if $ratio < 0;
                $ratio = 1 if $ratio > 1;
                $ratio = int( $ratio * 1000 + 0.5 ) / 1000;
                return if abs( $ratio - ( $node_now->split // 0.5 ) ) < 0.0005;
                $self_ref->_dispatch_callback( $id, 'on_change', $ratio );
            };
            my $end_cb = sub ( $gesture, $ox, $oy, $data ) {
                my $rec = $registry->{$id} or return;
                delete $rec->{drag_start};
            };
            connect_drag( $drag, 'drag-begin',  $begin_cb, undef, undef, 0 );
            connect_drag( $drag, 'drag-update', $drag_cb,  undef, undef, 0 );
            connect_drag( $drag, 'drag-end',    $end_cb,   undef, undef, 0 );
            gtk_widget_add_controller( $bar, $drag );
            my $rec = $self->_register_widget( $node, $bar, $surface_id, 'split_view' );
            $rec->{controller} = $drag;
            $rec->{callbacks}  = [ $begin_cb, $drag_cb, $end_cb ];
            $self->_mount_descendants( $node, $surface_id, $context );
            return;
        }
        if ( $type eq 'tab_panel' ) {
            my $id    = $node->id;
            my $strip = gtk_box_new( 0, 2 );    # GTK_ORIENTATION_HORIZONTAL
            gtk_widget_set_visible( $strip, 1 );
            my @buttons;
            my $leader;
            my $selected = $node->selected // 0;
            for my $i ( 0 .. $#{ $node->tabs // [] } ) {
                my $tab    = $node->tabs->[$i];
                my $button = gtk_toggle_button_new_with_label( '' . ( $tab->label // '' ) );
                gtk_toggle_button_set_group( $button, $leader ) if $leader;
                $leader //= $button;
                $suppress_events = 1;
                gtk_toggle_button_set_active( $button, $i == $selected ? 1 : 0 );
                $suppress_events = 0;
                gtk_box_append( $strip, $button );
                my $self_ref   = $self;
                my $toggled_cb = sub ( $widget, $data ) {
                    return if $self_ref->_suppressed;
                    return unless gtk_toggle_button_get_active($widget);
                    $self_ref->_dispatch_input( $id, 'on_select', $i );
                };
                connect_void( $button, 'toggled', $toggled_cb, undef, undef, 0 );
                push @buttons, { widget => $button, callback => $toggled_cb };
            }
            $self->_attach( $node, $strip, $surface_id, $context );
            my $rec = $self->_register_widget( $node, $strip, $surface_id, 'tab_panel' );
            $rec->{tab_buttons} = \@buttons;
            $self->_mount_descendants( $node, $surface_id, $context );
            return;
        }
        if ( $type eq 'scroll_view' ) {
            my $id     = $node->id;
            my $scroll = gtk_scrolled_window_new( undef, undef );
            my %policy = ( auto => 1, always => 0, never => 2 );    # GTK_POLICY_*
            gtk_scrolled_window_set_policy( $scroll, $policy{ $node->hscroll // 'auto' } // 1, $policy{ $node->vscroll // 'auto' } // 1 );
            gtk_widget_set_visible( gtk_scrolled_window_get_hscrollbar($scroll), ( $node->hscroll // 'auto' ) eq 'never' ? 0 : 1 );
            gtk_widget_set_visible( gtk_scrolled_window_get_vscrollbar($scroll), ( $node->vscroll // 'auto' ) eq 'never' ? 0 : 1 );
            my $inner = gtk_fixed_new();
            gtk_widget_set_size_request( $inner, int( $node->content_w // 0 ), int( $node->content_h // 0 ) );
            gtk_scrolled_window_set_child( $scroll, $inner );
            $self->_attach( $node, $scroll, $surface_id, $context );
            my $hadj      = gtk_scrolled_window_get_hadjustment($scroll);
            my $vadj      = gtk_scrolled_window_get_vadjustment($scroll);
            my $self_ref  = $self;
            my $scroll_cb = sub ( $adjustment, $data ) {
                return if $self_ref->_suppressed;
                my $x = gtk_adjustment_get_value($hadj);
                my $y = gtk_adjustment_get_value($vadj);
                $self_ref->_dispatch_callback( $id, 'on_scroll', $x, $y );
            };
            connect_void( $hadj, 'value-changed', $scroll_cb, undef, undef, 0 );
            connect_void( $vadj, 'value-changed', $scroll_cb, undef, undef, 0 );
            my $rec = $self->_register_widget( $node, $scroll, $surface_id, 'scroll_view' );
            $rec->{inner_fixed} = $inner;
            $rec->{hadj}        = $hadj;
            $rec->{vadj}        = $vadj;
            $rec->{callbacks}   = [$scroll_cb];
            $rec->{scroll_id}   = $context->{scroll_id};    # keep enclosing scroll, not self
            $self->_mount_descendants( $node, $surface_id, { scroll_id => $id } );
            return;
        }
        if ( $type eq 'tree_view' ) {
            my $id    = $node->id;
            my $view  = gtk_tree_view_new();
            my $str   = g_type_from_name('gchararray');
            my $store = $self->_new_model_store( \&gtk_tree_store_new_wide, [ $str, $str ] );
            my ( $path_by_value, $value_by_path ) = $self->_populate_tree_store( $store, $node );
            my $col = gtk_tree_view_column_new();
            gtk_tree_view_column_set_title( $col, '' );
            my $renderer = gtk_cell_renderer_text_new();
            gtk_tree_view_column_pack_start( $col, $renderer, 1 );
            gtk_tree_view_column_add_attribute( $col, $renderer, 'text', 0 );
            gtk_tree_view_append_column( $view, $col );
            gtk_tree_view_set_model( $view, $store );
            gtk_tree_view_set_headers_visible( $view, 0 );
            my $sel = gtk_tree_view_get_selection($view);
            gtk_tree_selection_set_mode( $sel, 1 );    # GTK_SELECTION_SINGLE
            my $self_ref   = $self;
            my $changed_cb = sub ( $selection, $data ) {
                return if $self_ref->_suppressed;
                my $model = undef;
                my $iter  = malloc(64);
                return unless gtk_tree_selection_get_selected( $selection, \$model, $iter );
                my $path    = $model ? gtk_tree_model_get_path( $model, $iter ) : undef;
                my $pathstr = $path  ? gtk_tree_path_to_string($path)           : undef;
                gtk_tree_path_free($path) if $path;
                free($iter);
                my $rec   = $registry->{$id};
                my $value = $rec && $pathstr && $rec->{value_by_path} ? $rec->{value_by_path}{$pathstr} : undef;
                $self_ref->_dispatch_input( $id, 'on_select', $value ) if defined $value;
            };
            connect_void( $sel, 'changed', $changed_cb, undef, undef, 0 );
            $self->_attach( $node, $view, $surface_id, $context );
            my $rec = $self->_register_widget( $node, $view, $surface_id, 'tree_view' );
            $rec->{store}         = $store;
            $rec->{tree_view}     = $view;
            $rec->{selection}     = $sel;
            $rec->{path_by_value} = $path_by_value;
            $rec->{value_by_path} = $value_by_path;
            $rec->{callbacks}     = [$changed_cb];
            $self->_apply_tree_expansion( $rec, $node->expanded // [] );
            $self->_select_tree_value( $rec, $node->value );
            return;
        }

        # ListView: a GtkTreeView backed by an all-string GtkListStore. This is
        # the deprecated GTK4 API, but it renders portable rows and columns
        # directly and lets us hit-test a right-clicked row for context menus.
        if ( $type eq 'list_view' ) {
            my $id   = $node->id;
            my $view = gtk_tree_view_new();
            my $cols = $node->columns // [];
            my $ncol = scalar @$cols || 1;
            my $str  = g_type_from_name('gchararray');
            warn "list_view has $ncol columns; GTK4 shows at most $MAX_STORE_COLS" if $ncol > $MAX_STORE_COLS;
            $ncol = $MAX_STORE_COLS                                                if $ncol > $MAX_STORE_COLS;

            # Text columns 0..n-1 are followed by one boolean slot for row
            # checkboxes and one integer slot per portable column for numeric
            # cell renderers.
            my @types      = ( ($str) x $ncol, g_type_from_name('gboolean'), ( g_type_from_name('gint') ) x $ncol );
            my $model_cols = scalar @types;
            my $store      = $self->_new_model_store( \&gtk_list_store_new_wide, \@types );
            $self->_attach( $node, $view, $surface_id, $context );
            my $rec = $self->_register_widget( $node, $view, $surface_id, 'list_view' );
            $rec->{store}          = $store;
            $rec->{tree_view}      = $view;
            $rec->{ncol}           = $ncol;
            $rec->{model_cols}     = $model_cols;
            $rec->{virtual}        = $node->virtual  ? 1                                                                                       : 0;
            $rec->{virtual_page}   = $rec->{virtual} ? ( ( $node->total_row_count < $VIRTUAL_PAGE ) ? $node->total_row_count : $VIRTUAL_PAGE ) : 0;
            $rec->{virtual_offset} = 0;
            $rec->{callbacks}      = [];    # keep signal closures alive for the widget's lifetime

            if ( $rec->{virtual} ) {
                $self->_populate_list_store( $store, $node, 0, $rec->{virtual_page} );
                my $total     = 0 + ( $node->total_row_count // 0 );
                my $upper     = $total > 0 ? $total - 1 : 0;
                my $adj       = gtk_adjustment_new( 0, 0, $upper, 1, $rec->{virtual_page}, $rec->{virtual_page} );
                my $scrollbar = gtk_scrollbar_new( 1, $adj );                                                        # GTK_ORIENTATION_VERTICAL
                my $self_ref  = $self;
                my $page_cb   = sub ( $adjustment, $data ) {
                    return if $self_ref->_suppressed;
                    my $offset = int( gtk_adjustment_get_value($adjustment) + 0.5 );
                    $self_ref->_refresh_virtual_page( $id, $offset );
                };
                connect_void( $adj, 'value-changed', $page_cb, undef, undef, 0 );
                $rec->{adj}           = $adj;
                $rec->{scrollbar}     = $scrollbar;
                $rec->{page_callback} = $page_cb;
                $self->_attach_virtual_scrollbar( $node, $scrollbar, $surface_id, $context );
            }
            else {
                $self->_populate_list_store( $store, $node );
            }
            $self->_build_list_view_columns( $rec, $view, $cols );
            gtk_tree_view_set_model( $view, $store );
            gtk_tree_view_set_headers_visible( $view, 1 );
            gtk_tree_view_set_headers_clickable( $view, 1 );
            gtk_tree_view_set_grid_lines( $view, $node->gridlines ? 3 : 0 );
            my $sel = gtk_tree_view_get_selection($view);
            gtk_tree_selection_set_mode( $sel, $node->multiselect ? 3 : 1 );
            my $self_ref = $self;
            my $sel_cb   = sub ( $selection, $data ) {
                return if $self_ref->_suppressed;
                my $rec_now = $registry->{$id} or return;
                my $indices = $self_ref->_list_view_selected_indices($rec_now);
                my @rows    = map { $self_ref->_list_view_row_at( $rec_now, $_ ) } @$indices;
                if ( $rec_now->{node} && $rec_now->{node}->multiselect ) {
                    $self_ref->_dispatch_callback( $id, 'on_select', $indices, \@rows );
                }
                elsif (@$indices) {
                    $self_ref->_dispatch_callback( $id, 'on_select', $indices->[0], $rows[0] );
                }
            };
            connect_void( $sel, 'changed', $sel_cb, undef, undef, 0 );
            push @{ $rec->{callbacks} }, $sel_cb;
            my $activate_cb = sub ( $widget, $path, $column, $data ) {
                my $idx = $self_ref->_list_view_index_from_path( $registry->{$id}, $path );
                return unless defined $idx;
                my $row = $self_ref->_list_view_row_at( $registry->{$id}, $idx );
                $self_ref->_dispatch_callback( $id, 'on_activate', $idx, $row );
            };
            connect_tree_row( $view, 'row-activated', $activate_cb, undef, undef, 0 );
            push @{ $rec->{callbacks} }, $activate_cb;
            $rec->{selection} = $sel;
            $self->_attach_context_menu( $rec, $view );
            $self->_list_view_apply_selection( $rec, $node->selected );
            if ( $rec->{virtual} && defined $node->scroll_to_row && $node->scroll_to_row >= 0 ) {
                $self->_list_view_scroll_to( $rec, $node->scroll_to_row );
            }
            return;
        }
        if ( $type eq 'canvas' ) {
            my $id       = $node->id;
            my $area     = gtk_drawing_area_new();
            my $self_ref = $self;
            my $draw_cb  = sub ( $widget, $cr, $w, $h, $data ) {
                $self_ref->_paint_canvas( $id, $w, $h, $cr );
            };
            gtk_drawing_area_set_draw_func( $area, $draw_cb, undef, undef );
            my $down      = 0;
            my $motion    = gtk_event_controller_motion_new();
            my $motion_cb = sub ( $controller, $x, $y, $data ) {
                $self_ref->_dispatch_pointer( $id, 'move', $x, $y, $down ? 1 : 0 );
            };
            connect_motion( $motion, 'motion', $motion_cb, undef, undef, 0 );
            gtk_widget_add_controller( $area, $motion );
            my $click      = gtk_gesture_click_new();
            my $pressed_cb = sub ( $gesture, $n_press, $x, $y, $data ) {
                $down = 1;
                $self_ref->_dispatch_pointer( $id, 'down', $x, $y, 1 );
            };
            my $released_cb = sub ( $gesture, $n_press, $x, $y, $data ) {
                $down = 0;
                $self_ref->_dispatch_pointer( $id, 'up', $x, $y, 0 );
            };
            connect_click( $click, 'pressed',  $pressed_cb,  undef, undef, 0 );
            connect_click( $click, 'released', $released_cb, undef, undef, 0 );
            gtk_widget_add_controller( $area, $click );
            $self->_attach( $node, $area, $surface_id, $context );
            my $rec = $self->_register_widget( $node, $area, $surface_id, 'canvas' );
            $rec->{draw_cb}     = $draw_cb;
            $rec->{controllers} = [ $motion,    $click ];
            $rec->{callbacks}   = [ $motion_cb, $pressed_cb, $released_cb ];
            return;
        }

        # Structural nodes have no backing control; their children share the
        # current fixed container and layout coordinates.
        $self->_register_widget( $node, undef, $surface_id, $type );
        $self->_mount_descendants( $node, $surface_id, $context );
        return;
    }

    # Build a GtkListStore/GtkTreeStore from an explicit list of GTypes. The
    # returned memory pin must stay alive only for the duration of the native
    # constructor call; GTK copies the types into the store.
    method _new_model_store ( $constructor, $types ) {
        my $count  = scalar @$types;
        my $buffer = malloc( $count * 8 );
        my $array  = cast( $buffer, Array [ UInt64, $count ] );
        $array->[$_] = int( $types->[$_] ) for 0 .. $count - 1;
        return $constructor->( $count, $buffer );
    }

    method _populate_tree_store ( $store, $node ) {
        gtk_tree_store_clear($store);
        my %path_by_value;
        my %value_by_path;
        my $walk;
        $walk = sub ( $items, $parent_iter ) {
            for my $item (@$items) {
                my ( $value, $label, $kids );
                if ( ref $item eq 'HASH' ) {
                    $value = exists $item->{value} ? $item->{value} : $item->{label};
                    $label = $item->{label}    // $value         // '';
                    $kids  = $item->{children} // $item->{nodes} // [];
                }
                else {
                    $value = $item;
                    $label = '' . ( $item // '' );
                    $kids  = [];
                }
                my $iter = malloc(64);
                gtk_tree_store_append( $store, $iter, $parent_iter );
                gtk_tree_store_set( $store, $iter, 0, '' . $label,           -1 );
                gtk_tree_store_set( $store, $iter, 1, '' . ( $value // '' ), -1 );
                my $path = gtk_tree_model_get_path( $store, $iter );
                if ($path) {
                    my $pathstr = gtk_tree_path_to_string($path);
                    if ( defined $pathstr ) {
                        $path_by_value{ '' . $value } = $pathstr;
                        $value_by_path{$pathstr} = $value;
                    }
                    gtk_tree_path_free($path);
                }
                $walk->( $kids, $iter ) if @$kids;

                # Keep the iter allocation alive: GTK iter handles are only valid
                # while their backing storage exists. A small per-populate leak is
                # preferable to a use-after-free during recursive inserts.
            }
        };
        $walk->( $node->nodes // [], 0 );

        # Return the maps instead of looking up the registry: the initial
        # populate happens before _register_widget has created the record.
        return ( \%path_by_value, \%value_by_path );
    }

    method _apply_tree_expansion ( $rec, $expanded ) {
        return unless $rec && $rec->{tree_view};
        my %want = map { '' . $_ => 1 } @$expanded;
        $self->_expand_tree_paths( $rec->{tree_view}, $rec->{path_by_value} // {}, \%want );
    }

    method _expand_tree_paths ( $view, $path_by_value, $want ) {
        return unless $view;
        my %paths;
        for my $value ( keys %$want ) {
            next unless $want->{$value};
            my $full  = $path_by_value->{$value} // next;
            my @parts = split /:/, $full;
            for my $i ( 1 .. @parts ) {
                $paths{ join ':', @parts[ 0 .. $i - 1 ] } = 1;
            }
        }
        for my $pathstr ( keys %paths ) {
            my $path = gtk_tree_path_new_from_string($pathstr);
            if ($path) {
                gtk_tree_view_expand_to_path( $view, $path );
                gtk_tree_path_free($path);
            }
        }
    }

    method _select_tree_value ( $rec, $value ) {
        return unless $rec && $rec->{selection} && defined $value;
        my $pathstr = ( $rec->{path_by_value} // {} )->{ '' . $value };
        return unless defined $pathstr;
        my $path = gtk_tree_path_new_from_string($pathstr);
        return unless $path;
        $suppress_events = 1;
        gtk_tree_selection_unselect_all( $rec->{selection} );
        gtk_tree_selection_select_path( $rec->{selection}, $path );
        $suppress_events = 0;
        gtk_tree_path_free($path);
    }

    method _on_button_click ($id) {
        my $rec  = $registry->{$id} or return;
        my $node = $rec->{node};
        return unless $node->can('on_click') && $node->on_click;
        $channel->put( $node->on_click ) if $channel;
    }

    # Format one portable cell value for display. Rows may be arrayrefs or
    # hashes keyed by column id/label; optional printf-style formats are applied
    # here so GTK only ever sees strings.
    method _cell_text ( $row, $col, $index ) {
        my $value;
        if ( ref $row eq 'HASH' ) {
            my $key = ref $col eq 'HASH' ? ( $col->{id} // $col->{label} // $col->{text} ) : $col;
            $value = $row->{$key};
            $value = $row->{ lc $key } unless defined $value;
        }
        elsif ( ref $row eq 'ARRAY' ) {
            $value = $row->[$index];
        }
        else {
            $value = $row;
        }
        $value = '' unless defined $value;
        if ( ref $col eq 'HASH' && $col->{format} ) {
            my $ok = eval { $value = sprintf $col->{format}, $value; 1 };
            warn "invalid list_view format: $@" unless $ok;
        }
        return '' . $value;
    }

    # Numeric helper columns (e.g. GtkCellRendererProgress) must receive a real
    # number. Derive it from the raw model value first; fall back to the first
    # number in formatted text, and never feed punctuation such as "." to '+'.
    method _cell_number ( $row, $col, $index ) {
        my $value;
        if ( ref $row eq 'HASH' ) {
            my $key = ref $col eq 'HASH' ? ( $col->{id} // $col->{label} // $col->{text} ) : $col;
            $value = $row->{$key};
            $value = $row->{ lc $key } unless defined $value;
        }
        elsif ( ref $row eq 'ARRAY' ) {
            $value = $row->[$index];
        }
        else {
            $value = $row;
        }
        if ( defined $value && !ref $value && $value =~ /^\s*-?\d+(?:\.\d+)?\s*$/ ) {
            return 0 + $value;
        }
        my $text = $self->_cell_text( $row, $col, $index );
        my ($number) = $text =~ /(-?\d+(?:\.\d+)?)/;
        return defined $number ? 0 + $number : 0;
    }

    method _build_list_view_columns ( $rec, $view, $cols ) {
        my $ncol     = $rec->{ncol};
        my $id       = $rec->{node}->id;
        my $self_ref = $self;
        $rec->{sort_columns} = {};
        for my $c ( 0 .. $#$cols ) {
            my $coldef = $cols->[$c];
            my $label  = ref $coldef eq 'HASH' ? ( $coldef->{label} // $coldef->{text} // '' ) : $coldef;
            my $width  = ref $coldef eq 'HASH' ? ( $coldef->{width} // 100 )    : 100;
            my $align  = ref $coldef eq 'HASH' ? ( $coldef->{align} // 'left' ) : 'left';
            my $type   = ref $coldef eq 'HASH' ? ( $coldef->{type}  // 'text' ) : 'text';
            my $column = gtk_tree_view_column_new();
            gtk_tree_view_column_set_title( $column, '' . $label );
            gtk_tree_view_column_set_fixed_width( $column, int($width) || 100 );
            gtk_tree_view_column_set_resizable( $column, 1 );

            if ( $rec->{node}->checkboxes && $c == 0 ) {
                my $toggle = gtk_cell_renderer_toggle_new();
                g_object_set_bool( $toggle, 'activatable', 1, 0 );
                gtk_tree_view_column_pack_start( $column, $toggle, 0 );
                gtk_tree_view_column_add_attribute( $column, $toggle, 'active', $ncol );
                my $check_cb = sub ( $renderer, $pathstr, $data ) {
                    return if $self_ref->_suppressed;
                    my $rec_now = $registry->{$id} or return;
                    my $idx     = $self_ref->_list_view_index_from_path_string( $rec_now, $pathstr );
                    return unless defined $idx;
                    my $row     = $self_ref->_list_view_row_at( $rec_now, $idx );
                    my $checked = ref $row eq 'HASH' ? ( $row->{checked} ? 0 : 1 ) : 1;
                    $self_ref->_dispatch_callback( $id, 'on_check', $idx, $row, $checked );
                };
                connect_cell_toggled( $toggle, 'toggled', $check_cb, undef, undef, 0 );
                push @{ $rec->{callbacks} }, $check_cb;
            }
            my $renderer;
            if ( $type eq 'progress_bar' ) {
                $renderer = gtk_cell_renderer_progress_new();
                gtk_cell_renderer_set_alignment( $renderer, 0.5, 0.5 );
                gtk_tree_view_column_pack_start( $column, $renderer, 1 );
                gtk_tree_view_column_add_attribute( $column, $renderer, 'value', $ncol + 1 + $c );
                gtk_tree_view_column_add_attribute( $column, $renderer, 'text',  $c );
            }
            else {
                $renderer = gtk_cell_renderer_text_new();
                gtk_cell_renderer_set_alignment( $renderer, $align eq 'right' ? 1.0 : $align eq 'center' ? 0.5 : 0.0, 0.5 );
                g_object_set_str( $renderer, 'cell-background', '#E2EEF9', 0 ) if $type eq 'badge';
                g_object_set_bool( $renderer, 'editable', ( ref $coldef eq 'HASH' && $coldef->{editable} ) ? 1 : 0, 0 );
                gtk_tree_view_column_pack_start( $column, $renderer, 1 );
                gtk_tree_view_column_add_attribute( $column, $renderer, 'text', $c );
                if ( ref $coldef eq 'HASH' && $coldef->{editable} ) {
                    my $col_id  = $coldef->{id} // $label;
                    my $edit_cb = sub ( $r, $pathstr, $new_text, $data ) {
                        my $rec_now = $registry->{$id} or return;
                        my $idx     = $self_ref->_list_view_index_from_path_string( $rec_now, $pathstr );
                        return unless defined $idx;
                        $self_ref->_dispatch_callback( $id, 'on_edit', $idx, $col_id, $new_text );
                    };
                    connect_edited( $renderer, 'edited', $edit_cb, undef, undef, 0 );
                    push @{ $rec->{callbacks} }, $edit_cb;
                }
            }
            if ( $rec->{node}->can('on_sort') && $rec->{node}->on_sort ) {
                my $col_id = ref $coldef eq 'HASH' ? ( $coldef->{id} // $label ) : $label;
                $rec->{sort_columns}{ $self->_widget_key($column) } = $col_id;
                my $sort_cb = sub ( $column_widget, $data ) {
                    my $rec_now = $registry->{$id} or return;
                    my $cid     = $rec_now->{sort_columns}{ $self_ref->_widget_key($column_widget) };
                    return unless defined $cid;
                    my $node_now = $rec_now->{node};
                    my $dir      = ( $node_now->sort_column // '' ) eq $cid && ( $node_now->sort_direction // 'asc' ) eq 'asc' ? 'desc' : 'asc';
                    $self_ref->_dispatch_callback( $id, 'on_sort', $cid, $dir );
                };
                connect_void( $column, 'clicked', $sort_cb, undef, undef, 0 );
                push @{ $rec->{callbacks} }, $sort_cb;
            }
            gtk_tree_view_append_column( $view, $column );
        }
    }

    method _populate_list_store ( $store, $node, $offset = 0, $page = undef ) {
        my $cols = $node->columns // [];
        my @rows;
        if ( $node->virtual && defined $page ) {
            my $on_row = $node->on_row;
            for my $i ( 0 .. $page - 1 ) {
                my $row = $on_row ? eval { $on_row->( $offset + $i ) } : undef;
                warn "virtual on_row failed: $@" if $@;
                push @rows, $row if defined $row;
            }
        }
        else {
            @rows = @{ $node->rows // [] };
        }
        my $ncol = scalar @$cols || 1;
        gtk_list_store_clear($store);
        my $iter = malloc(64);
        for my $row (@rows) {
            gtk_list_store_append( $store, $iter );
            for my $c ( 0 .. $#$cols ) {
                my $text = $self->_cell_text( $row, $cols->[$c], $c );
                gtk_list_store_set( $store, $iter, $c, $text, -1 );
                gtk_list_store_set_int( $store, $iter, $ncol + 1 + $c, int( $self->_cell_number( $row, $cols->[$c], $c ) + 0.5 ), -1 );
            }
            my $checked = ref $row eq 'HASH' && $row->{checked} ? 1 : 0;
            gtk_list_store_set_int( $store, $iter, $ncol, $checked, -1 );
        }
        free($iter);
    }

    method _list_view_index_from_path_string ( $rec, $pathstr ) {
        return undef unless defined $pathstr;
        my ($rel) = $pathstr =~ /^(\d+)/;
        return undef unless defined $rel;
        my $idx = $rec->{virtual} ? $rel + ( $rec->{virtual_offset} // 0 ) : $rel;
        return $idx;
    }

    method _list_view_index_from_path ( $rec, $path ) {
        return undef unless $path;
        my $pathstr = gtk_tree_path_to_string($path);
        return $self->_list_view_index_from_path_string( $rec, $pathstr );
    }

    method _list_view_row_at ( $rec, $index ) {
        return undef unless defined $index && $rec;
        my $node = $rec->{node};
        if ( $rec->{virtual} ) {
            my $cb = $node->on_row;
            return $cb ? eval { $cb->($index) } : undef;
        }
        my $rows = $node->rows // [];
        return $index >= 0 && $index < @$rows ? $rows->[$index] : undef;
    }

    method _list_view_selected_indices ($rec) {
        return [] unless $rec && $rec->{selection};
        my $list = gtk_tree_selection_get_selected_rows( $rec->{selection}, undef );
        my @indices;
        if ($list) {
            my $len = g_list_length($list);
            for my $i ( 0 .. $len - 1 ) {
                my $path = g_list_nth_data( $list, $i );
                my $idx  = $self->_list_view_index_from_path( $rec, $path );
                push @indices, $idx if defined $idx;
                gtk_tree_path_free($path) if $path;
            }
            g_list_free($list);
        }
        return \@indices;
    }

    method _list_view_apply_selection ( $rec, $selected ) {
        return unless $rec && $rec->{selection};
        my @indices;
        if ( ref $selected eq 'ARRAY' ) {
            @indices = @$selected;
        }
        elsif ( defined $selected && $selected >= 0 ) {
            @indices = ($selected);
        }
        my $was_suppressed = $suppress_events;
        $suppress_events = 1;
        gtk_tree_selection_unselect_all( $rec->{selection} );
        my $offset = $rec->{virtual} ? ( $rec->{virtual_offset} // 0 ) : 0;
        for my $idx (@indices) {
            my $rel = $idx - $offset;
            next if $rel < 0;
            my $path = gtk_tree_path_new_from_string("$rel");
            next unless $path;
            gtk_tree_selection_select_path( $rec->{selection}, $path );
            gtk_tree_path_free($path);
        }
        $suppress_events = $was_suppressed;
    }

    method _refresh_virtual_page ( $id, $offset ) {
        my $rec = $registry->{$id} or return;
        return unless $rec->{virtual} && $rec->{store};
        my $page  = $rec->{virtual_page} || 1;
        my $total = $rec->{node}->total_row_count // 0;
        $offset                = 0              if $offset < 0;
        $offset                = $total - $page if $offset > $total - $page;
        $offset                = 0              if $offset < 0;
        $rec->{virtual_offset} = $offset;

        # Clearing/refilling the store emits GtkTreeSelection::changed with an
        # empty selection; suppress it so the model never sees a spurious
        # on_select([]) that would wipe the real selection on the next render.
        my $was_suppressed = $suppress_events;
        $suppress_events = 1;
        $self->_populate_list_store( $rec->{store}, $rec->{node}, $offset, $page );
        $self->_list_view_apply_selection( $rec, $rec->{node}->selected );
        $suppress_events = $was_suppressed;
    }

    method _list_view_scroll_to ( $rec, $index ) {
        return unless $rec && $rec->{virtual} && $rec->{adj};
        my $total = $rec->{node}->total_row_count // 0;
        my $page  = $rec->{virtual_page} || 1;
        my $max   = $total > $page ? $total - $page : 0;
        my $value = $index - int( $page / 2 );
        $value           = 0    if $value < 0;
        $value           = $max if $value > $max;
        $suppress_events = 1;
        gtk_adjustment_set_value( $rec->{adj}, $value );
        $suppress_events = 0;
        $self->_refresh_virtual_page( $rec->{node}->id, int $value );
    }

    method _list_view_target_at ( $rec, $view, $x, $y ) {
        return undef unless $rec->{tree_view};

        # The gesture gives widget-relative coordinates, but get_path_at_pos
        # expects bin-window coordinates (offset by the header row). Convert
        # before hit-testing so the reported row matches what was clicked.
        my ( $bx, $by ) = ( 0, 0 );
        gtk_tree_view_convert_widget_to_bin_window_coords( $view, int $x, int $y, \$bx, \$by );

        # GTK writes the GtkTreePath* through a pointer-to-pointer out param;
        # Affix marshals a scalar ref for that slot and wraps the result as a
        # Pointer[Void] object we can pass straight back to GTK.
        my $treepath;
        my $col = malloc(8);
        my $cx  = 0;
        my $cy  = 0;
        my $ok  = gtk_tree_view_get_path_at_pos( $view, $bx, $by, \$treepath, $col, \$cx, \$cy );
        if ( !$ok ) {
            free($col);
            return undef;
        }
        my $index = undef;
        if ($treepath) {
            my $pathstr = gtk_tree_path_to_string($treepath);
            $index = $self->_list_view_index_from_path_string( $rec, $pathstr );
            gtk_tree_path_free($treepath);
        }
        free($col);
        my $node = $rec->{node};
        return undef unless defined $index && $index >= 0;
        my $row = $self->_list_view_row_at( $rec, $index );
        return undef unless defined $row;
        my $cols = $node->columns // [];
        if ( ref $row eq 'HASH' ) {
            my %target = %$row;
            $target{index} = $index;
            return \%target;
        }
        my %target;
        for my $c ( 0 .. $#$cols ) {
            my $col   = $cols->[$c];
            my $label = ref $col eq 'HASH' ? ( $col->{label} // $col->{id} // $c ) : $col;
            $target{ lc $label } = $row->[$c] if ref $row eq 'ARRAY' && defined $row->[$c];
        }
        $target{index} = $index;
        return \%target;
    }

    # Resolve a portable context_menu descriptor into a flat item array. Static
    # arrays and legacy Menu/MenuItem node trees are both supported, matching
    # the Win32 driver's normalisation.
    method _context_menu_items ( $rec, $widget, $x, $y ) {
        my $node = $rec->{node}        or return [];
        my $def  = $node->context_menu or return [];
        my $cm;
        if ( ref $def eq 'CODE' ) {
            if ( $node->type eq 'list_view' ) {
                my $target  = $self->_list_view_target_at( $rec, $widget, $x, $y );
                my $indices = $self->_list_view_selected_indices($rec);
                if ( !@$indices && $target ) {
                    $indices = [ $target->{index} ];
                }
                my @sel_rows = map { $self->_list_view_row_at( $rec, $_ ) } @$indices;

                # Dev style sub ($target) is the common case. Call it first so a
                # 1-arg signature never sees "Too many arguments"; only a 2-arg
                # sub should raise "Not enough arguments" here. Localise $@ so
                # the swallowed arity error cannot leak into Affix's callback
                # trampoline (which prints any stale $@ as "Perl callback died").
                {
                    local $@;
                    my $ok = eval { $cm = $def->($target); 1 };
                    if ( !$ok ) {
                        my $err = $@;
                        die $err unless $err =~ /Not enough arguments/;
                        $cm = $def->( $indices, \@sel_rows );
                    }
                }
            }
            else {
                $cm = $def->();
            }
        }
        else {
            $cm = $def;
        }
        return [] unless $cm;
        if ( ref $cm eq 'ARRAY' ) {
            return $cm;
        }
        if ( $cm->can('items') ) {
            return [
                map {
                    my $it = $_;
                    if ( $it->can('type') && $it->type eq 'menu_separator' ) {
                        { separator => 1 };
                    }
                    elsif ( $it->can('label') ) {
                        { label => $it->label, id => $it->id, checked => $it->checked, enabled => $it->enabled, on_click => $it->on_click };
                    }
                    else { () }
                } @{ $cm->items }
            ];
        }
        return [];
    }

    method _show_context_menu ( $rec, $widget, $x, $y ) {
        my $items = $self->_context_menu_items( $rec, $widget, $x, $y );
        return unless @$items;

        # Replace any popover left over from a previous right-click.
        if ( my $old = $rec->{context_popover} ) {
            gtk_popover_popdown($old);
            gtk_widget_unparent($old);
            delete $rec->{context_popover};
            $rec->{context_callbacks} = [];
        }
        my $pop = gtk_popover_new();

        # GtkTreeView's CSS node handling does not cooperate with popover
        # children, so anchor popovers on the containing fixed surface while
        # still resolving coordinates against the clicked widget.
        my $anchor = $rec->{kind} eq 'list_view' ? ( $self->_fixed( $rec->{surface} ) // $widget ) : $widget;
        gtk_widget_set_parent( $pop, $anchor );
        my $box = gtk_box_new( 1, 0 );    # GTK_ORIENTATION_VERTICAL
        gtk_popover_set_child( $pop, $box );
        my @callbacks;
        for my $it (@$items) {
            if ( $it->{separator} ) {
                gtk_box_append( $box, gtk_separator_new(1) );
                next;
            }
            my $button = gtk_button_new_with_label( '' . ( $it->{label} // '' ) );
            gtk_widget_set_sensitive( $button, ( $it->{enabled} // 1 ) ? 1 : 0 );
            my $action = $it->{on_click};
            my $cb     = sub ( $w, $data ) {

                # Fully dismiss the popover before dispatching. A popdown alone
                # can leave the widget parented during a re-render, so remove it
                # from the anchor and clear the registry references as well.
                gtk_popover_popdown($pop);
                if ( $rec->{context_popover} && "$rec->{context_popover}" eq "$pop" ) {
                    gtk_widget_unparent($pop);
                    delete $rec->{context_popover};
                    $rec->{context_callbacks} = [];
                }
                return unless defined $action;
                if ( ref $action eq 'HASH' ) {
                    $channel->put($action) if $channel;
                }
                elsif ( ref $action eq 'CODE' ) {
                    my $msg = eval { $action->( $it->{id} ) };
                    warn "context menu action failed: $@" if $@;
                    $channel->put($msg)                   if $channel && defined $msg;
                }
            };
            connect_void( $button, 'clicked', $cb, undef, undef, 0 );
            push @callbacks, $cb;
            gtk_box_append( $box, $button );
        }
        if ( $anchor ne $widget ) {

            # Gesture coordinates are widget-local; the popover points in
            # anchor (fixed) space, so add the node's laid-out origin.
            my $rect = malloc( sizeof( UjiGdkRectangle() ) );
            my $r    = cast( $rect, UjiGdkRectangle() );
            ( $r->{x}, $r->{y}, $r->{width}, $r->{height} ) = ( int( ( $rec->{node}->bx // 0 ) + $x ), int( ( $rec->{node}->by // 0 ) + $y ), 1, 1 );
            gtk_popover_set_pointing_to( $pop, $rect );
            free($rect);
        }
        gtk_popover_popup($pop);
        $rec->{context_popover}   = $pop;
        $rec->{context_callbacks} = \@callbacks;
    }

    method _attach_context_menu ( $rec, $widget ) {
        my $node = $rec->{node};
        return unless $widget && $node && $node->can('context_menu') && $node->context_menu;
        my $gesture = gtk_gesture_click_new();
        gtk_gesture_single_set_button( $gesture, 3 );    # right button
        my $self_ref = $self;
        my $cb       = sub ( $g, $n_press, $x, $y, $data ) {
            $self_ref->_show_context_menu( $rec, $widget, $x, $y );
        };
        connect_click( $gesture, 'pressed', $cb, undef, undef, 0 );
        gtk_widget_add_controller( $widget, $gesture );
        push @{ $rec->{controllers} //= [] }, $gesture;
        push @{ $rec->{callbacks}   //= [] }, $cb;
    }
    method _suppressed () {$suppress_events}

    # Route a widget value change through the portable callback into the app
    # channel. Callback failures are contained so a bad handler cannot break
    # the GTK main loop.
    method _dispatch_input ( $id, $callback, $value ) {
        my $rec  = $registry->{$id} or return;
        my $node = $rec->{node};
        my $cb   = $node && $node->can($callback) ? $node->$callback : undef;
        return unless $cb;
        my $action = eval { $cb->($value) };
        warn "$callback for $id failed: $@" if $@;
        $channel->put($action)              if $channel && defined $action;
    }

    # Read a GtkTextBuffer without allocating a typed GtkTextIter: the iterator
    # is an opaque struct, so a generously sized scratch buffer is sufficient
    # for the get_start_iter/get_end_iter calls.
    method _buffer_text ($buffer) {
        my $start = malloc(256);
        my $end   = malloc(256);
        gtk_text_buffer_get_start_iter( $buffer, $start );
        gtk_text_buffer_get_end_iter( $buffer, $end );
        my $text = gtk_text_buffer_get_text( $buffer, $start, $end, 0 );
        free($start);
        free($end);
        return $text;
    }

    method _dispatch_pointer ( $id, $kind, $x, $y, $buttons ) {
        my $rec  = $registry->{$id} or return;
        my $node = $rec->{node};
        return unless $node && $node->type eq 'canvas';
        my %name   = ( down => 'on_pointer_down', move => 'on_pointer_move', up => 'on_pointer_up' );
        my $method = $name{$kind} or return;
        my $cb     = $node->can($method) ? $node->$method : undef;
        return unless $cb;
        my $action = eval { $cb->( $x, $y, $buttons ) };
        warn "canvas $method failed: $@" if $@;
        $channel->put($action)           if $channel && defined $action;
    }
    method _draw_for ( $cr, $w, $h ) { Uji::Draw::GTK4->new( cr => $cr, w => $w, h => $h ) }

    method _paint_canvas ( $id, $w, $h, $cr ) {
        my $rec  = $registry->{$id} or return;
        my $node = $rec->{node};
        return unless $node && $w > 0 && $h > 0;
        my $draw = $self->_draw_for( $cr, $w, $h );
        $draw->clear( $node->background // '#F0F0F0' );
        if ( my $cb = $node->on_draw ) {
            my $ok = eval { $cb->($draw); 1 };
            warn "canvas on_draw failed: $@" unless $ok;
        }
    }

    method _handle_close_request ($surface_id) {
        my $cb = $self->_get_close_request_handler;
        return 1 unless $cb;                                   # no subscription veto: allow the close
        my $allowed = eval { $cb->($surface_id) };
        warn "close request failed: $@" if $@;
        return defined $allowed ? ( $allowed ? 1 : 0 ) : 1;    # semantic: 1 allows, 0 vetoes
    }

    method update_registry ($node) {
        my $rec = $registry->{ $node->id } or return 1;
        $rec->{node} = $node;
        if ( $node->type eq 'window' ) {
            $surfaces->{ $node->id }{node} = $node if exists $surfaces->{ $node->id };
        }
        return 1;
    }

    method set_prop ( $id, $prop, $value ) {
        my $rec    = $registry->{$id} or return 1;
        my $widget = $rec->{widget};
        my $node   = $rec->{node};
        if ( $prop eq 'title' && $rec->{kind} eq 'window' && $widget ) {
            gtk_window_set_title( $widget, '' . ( $value // '' ) );
        }
        elsif ( $prop eq 'menu_bar' && $rec->{kind} eq 'window' ) {
            $self->_mount_menu_bar( $rec->{surface} );
        }
        elsif ( $prop eq 'label' && $widget ) {
            if ( $rec->{kind} eq 'button' ) {
                gtk_button_set_label( $widget, '' . ( $value // '' ) );
            }
            elsif ( $rec->{kind} eq 'text' ) {
                gtk_label_set_text( $widget, '' . ( $value // '' ) );
            }
            elsif ( $rec->{kind} =~ /^(?:checkbox|toggle_switch|radio)$/ ) {
                gtk_check_button_set_label( $widget, '' . ( $value // '' ) );
            }
            elsif ( $rec->{kind} eq 'group_box' ) {
                gtk_frame_set_label( $widget, '' . ( $value // '' ) );
            }
        }
        elsif ( $prop eq 'value' ) {
            my $text = '' . ( $value // '' );
            $suppress_events = 1;
            if ( ( $rec->{kind} eq 'text_input' || $rec->{kind} eq 'password' ) && $widget ) {

                # Two-way binding echoes the user's own keystrokes back here.
                # gtk_editable_set_text() clears and reinserts, which snaps the
                # cursor to 0; skip the no-op case and restore position otherwise.
                if ( gtk_editable_get_text($widget) ne $text ) {
                    my $pos = gtk_editable_get_position($widget);
                    gtk_editable_set_text( $widget, $text );
                    my $len = length $text;
                    $pos = $len if $pos > $len;
                    gtk_editable_set_position( $widget, $pos );
                }
            }
            elsif ( $rec->{kind} eq 'multiline_text' && $rec->{buffer} ) {

                # Same round-trip guard for GtkTextBuffer.
                gtk_text_buffer_set_text( $rec->{buffer}, $text, -1 ) if $self->_buffer_text( $rec->{buffer} ) ne $text;
            }
            elsif ( $rec->{kind} eq 'slider' && $widget ) {
                gtk_range_set_value( $widget, 0 + ( $value // 0 ) );
            }
            elsif ( $rec->{kind} eq 'radio_group' ) {
                for my $child ( @{ $node->children // [] } ) {
                    my $crec = $registry->{ $child->id } or next;
                    next unless $crec->{widget};
                    gtk_check_button_set_active( $crec->{widget}, ( $child->value // '' ) eq ( $value // '' ) ? 1 : 0 );
                }
            }
            elsif ( $rec->{kind} eq 'progress_bar' && $widget && !$node->indeterminate ) {
                gtk_progress_bar_set_fraction( $widget, $self->_progress_fraction($node) );
            }
            elsif ( $rec->{kind} eq 'combo_box' && $widget ) {
                my $options = $self->_combo_options($node);
                my $index   = -1;
                for my $i ( 0 .. $#$options ) {
                    if ( ( '' . $options->[$i]{value} ) eq ( '' . ( $value // '' ) ) ) {
                        $index = $i;
                        last;
                    }
                }
                gtk_combo_box_set_active( $widget, $index );
                if ( $node->editable && $index < 0 ) {

                    # Free-form text: no option matches, so the entry itself is
                    # the value. gtk_editable_set_text() clears a combo's active
                    # item, so only touch the entry when there is no active item
                    # to preserve (otherwise set_active already shows the label).
                    my $child = gtk_combo_box_get_child($widget);
                    gtk_editable_set_text( $child, $text ) if $child;
                }
            }
            elsif ( $rec->{kind} eq 'tree_view' ) {
                $self->_select_tree_value( $rec, $value );
            }
            $suppress_events = 0;
        }
        elsif ( $prop eq 'options' && $widget && $rec->{kind} eq 'combo_box' ) {
            $suppress_events = 1;
            gtk_combo_box_text_remove_all($widget);
            for my $opt ( @{ $self->_combo_options($node) } ) {
                gtk_combo_box_text_append_text( $widget, '' . $opt->{label} );
            }
            my $options = $self->_combo_options($node);
            my $index   = -1;
            for my $i ( 0 .. $#$options ) {
                if ( ( '' . $options->[$i]{value} ) eq ( '' . ( $node->value // '' ) ) ) {
                    $index = $i;
                    last;
                }
            }
            gtk_combo_box_set_active( $widget, $index );
            $suppress_events = 0;
        }
        elsif ( $prop eq 'checked' && $widget ) {
            if ( $rec->{kind} eq 'checkbox' || $rec->{kind} eq 'toggle_switch' ) {
                $suppress_events = 1;
                gtk_check_button_set_active( $widget, $value ? 1 : 0 );
                $suppress_events = 0;
            }
        }
        elsif ( $prop eq 'readonly' && $widget ) {
            gtk_editable_set_editable( $widget, $value ? 0 : 1 ) if $rec->{kind} eq 'text_input' || $rec->{kind} eq 'password';
        }
        elsif ( $prop eq 'maxlength' && $widget ) {
            gtk_entry_set_max_length( $widget, int $value ) if $rec->{kind} eq 'text_input' || $rec->{kind} eq 'password';
        }
        elsif ( $prop eq 'step' && $widget && $rec->{kind} eq 'slider' ) {
            my $step = 0 + ( $value // 1 );
            $step = 1 if $step < 1;
            gtk_range_set_increments( $widget, $step, $step );
        }
        elsif ( ( $prop eq 'min' || $prop eq 'max' ) && $widget && $rec->{kind} eq 'slider' ) {
            my $min = $prop eq 'min' ? 0 + $value : 0 + ( $node->min // 0 );
            my $max = $prop eq 'max' ? 0 + $value : 0 + ( $node->max // 100 );
            my $adj = gtk_range_get_adjustment($widget);
            $suppress_events = 1;
            gtk_adjustment_set_lower( $adj, $min );
            gtk_adjustment_set_upper( $adj, $max );
            gtk_range_set_value( $widget, $min ) if $prop eq 'min';
            gtk_range_set_value( $widget, $max ) if $prop eq 'max';
            $suppress_events = 0;
        }
        elsif ( ( $prop eq 'min' || $prop eq 'max' ) && $widget && $rec->{kind} eq 'progress_bar' ) {
            gtk_progress_bar_set_fraction( $widget, $self->_progress_fraction($node) );
        }
        elsif ( $prop eq 'indeterminate' && $widget && $rec->{kind} eq 'progress_bar' ) {
            if ($value) {
                gtk_progress_bar_set_pulse_step( $widget, 0.05 );
                gtk_progress_bar_pulse($widget);
            }
            else {
                gtk_progress_bar_set_fraction( $widget, $self->_progress_fraction($node) );
            }
        }
        elsif ( $prop eq 'focused' && $widget ) {
            gtk_widget_grab_focus($widget) if $value;
        }
        elsif ( $prop eq 'enabled' && $widget ) {
            gtk_widget_set_sensitive( $widget, $value ? 1 : 0 );
        }
        elsif ( $prop eq 'visible' && $widget ) {
            gtk_widget_set_visible( $widget, $value ? 1 : 0 );
        }
        elsif ( $prop eq 'tooltip' && $widget ) {
            gtk_widget_set_tooltip_text( $widget, defined $value ? '' . $value : undef );
        }
        elsif ( $prop eq 'maximized' && $widget && $rec->{kind} eq 'window' ) {
            $value ? gtk_window_maximize($widget) : gtk_window_unmaximize($widget);
        }
        elsif ( $prop eq 'minimized' && $widget && $rec->{kind} eq 'window' ) {
            $value ? gtk_window_minimize($widget) : gtk_window_unminimize($widget);
        }
        elsif ( $prop eq 'resizable' && $widget && $rec->{kind} eq 'window' ) {
            gtk_window_set_resizable( $widget, $value ? 1 : 0 );
        }
        elsif ( $prop eq 'rows' && $rec->{kind} eq 'list_view' && $rec->{store} && $node ) {

            # Reconciler passes the whole new node; repopulate the visible page.
            if ( $rec->{virtual} ) {
                $self->_refresh_virtual_page( $id, $rec->{virtual_offset} // 0 );
            }
            else {
                my $indices = $self->_list_view_selected_indices($rec);

                # Suppress the 'changed' signal emitted by clearing the store:
                # without this it dispatches on_select([], []) which clears the
                # model's selection before we can restore the captured indices.
                my $was_suppressed = $suppress_events;
                $suppress_events = 1;
                $self->_populate_list_store( $rec->{store}, $node );
                $self->_list_view_apply_selection( $rec, $indices );
                $suppress_events = $was_suppressed;
            }
        }
        elsif ( $prop eq 'columns' && $rec->{kind} eq 'list_view' && $rec->{tree_view} && $node ) {

            # Rebuild header/cell renderers when the portable column set changes.
            while ( gtk_tree_view_get_n_columns( $rec->{tree_view} ) ) {
                my $column = gtk_tree_view_get_column( $rec->{tree_view}, 0 );
                last unless $column;
                gtk_tree_view_remove_column( $rec->{tree_view}, $column );
            }
            $rec->{ncol} = scalar @{ $node->columns // [] } || 1;
            $self->_build_list_view_columns( $rec, $rec->{tree_view}, $node->columns // [] );
        }
        elsif ( $prop eq 'selected' && $rec->{kind} eq 'list_view' ) {
            $self->_list_view_apply_selection( $rec, $value );
        }
        elsif ( $prop eq 'selected' && $rec->{kind} eq 'tab_panel' ) {
            $suppress_events = 1;
            for my $i ( 0 .. $#{ $rec->{tab_buttons} // [] } ) {
                my $button = $rec->{tab_buttons}->[$i]{widget};
                gtk_toggle_button_set_active( $button, $i == ( $value // 0 ) ? 1 : 0 ) if $button;
            }
            $suppress_events = 0;
        }
        elsif ( $prop eq 'selected' && $rec->{kind} eq 'tree_view' ) {
            $self->_select_tree_value( $rec, $value );
        }
        elsif ( $prop eq 'nodes' && $rec->{kind} eq 'tree_view' && $rec->{store} ) {
            ( $rec->{path_by_value}, $rec->{value_by_path} ) = $self->_populate_tree_store( $rec->{store}, $node );
            $self->_apply_tree_expansion( $rec, $node->expanded // [] );
            $self->_select_tree_value( $rec, $node->value );
        }
        elsif ( $prop eq 'expanded' && $rec->{kind} eq 'tree_view' ) {
            $self->_apply_tree_expansion( $rec, $value // [] );
        }
        elsif ( $prop eq 'split' && $rec->{kind} eq 'split_view' ) {

            # Layout recomputes the bar bounds; nothing extra to mirror natively.
        }
        elsif ( $prop eq 'scroll_x' && $rec->{kind} eq 'scroll_view' && $rec->{hadj} ) {
            $suppress_events = 1;
            gtk_adjustment_set_value( $rec->{hadj}, 0 + ( $value // 0 ) );
            $suppress_events = 0;
        }
        elsif ( $prop eq 'scroll_y' && $rec->{kind} eq 'scroll_view' && $rec->{vadj} ) {
            $suppress_events = 1;
            gtk_adjustment_set_value( $rec->{vadj}, 0 + ( $value // 0 ) );
            $suppress_events = 0;
        }
        elsif ( $prop eq 'scroll_to_row' && $rec->{kind} eq 'list_view' && $rec->{virtual} ) {
            $self->_list_view_scroll_to( $rec, $value ) if defined $value && $value >= 0;
        }
        elsif ( $prop eq 'on_draw' || $prop eq 'redraw' || $prop eq 'background' ) {
            gtk_widget_queue_draw($widget) if $widget && $rec->{kind} eq 'canvas';
        }
        elsif ( $prop =~ /^(?:min|max)_[wh]$/ && $widget && $node && $rec->{kind} eq 'window' ) {

            # Apply the *declared* constraints, never the current bounds.
            # -1 clears a GTK size request so the window can shrink again once
            # the constraints are toggled off.
            gtk_widget_set_size_request( $widget, int( $node->min_w || -1 ), int( $node->min_h || -1 ) );
            $self->_constrain_window_size( $node, $widget );
        }
        return 1;
    }

    method move_widget ( $id, $x, $y, $w, $h ) {
        my $rec = $registry->{$id} or return 1;
        if ( $rec->{kind} eq 'window' && $rec->{widget} ) {
            gtk_window_set_default_size( $rec->{widget}, int $w, int $h );
            return 1;
        }
        return 1 unless $rec->{widget};
        my $fixed = $self->_fixed_for( $rec->{surface}, { scroll_id => $rec->{scroll_id} } ) or return 1;
        my ( $px, $py ) = ( $x // 0, $y // 0 );
        my ( $pw, $ph ) = ( int $w, int $h );
        if ( $rec->{kind} eq 'split_view' && $rec->{node} ) {
            my $n = $rec->{node};
            $px = $n->bar_bx if $n->can('bar_bx');
            $py = $n->bar_by if $n->can('bar_by');
            $pw = $n->bar_bw if $n->can('bar_bw');
            $ph = $n->bar_bh if $n->can('bar_bh');
        }
        elsif ( $rec->{kind} eq 'list_view' && $rec->{virtual} ) {
            $pw = ( int $w ) - 16;    # leave room for the virtual scrollbar
            $pw = 0 if $pw < 0;
        }
        elsif ( $rec->{kind} eq 'tab_panel' ) {
            $ph = 32;                 # only the tab strip, not the whole panel
        }
        gtk_fixed_move( $fixed, $rec->{widget}, $px + 0.0, $py + 0.0 );
        gtk_widget_set_size_request( $rec->{widget}, $pw, $ph );
        if ( $rec->{scrollbar} ) {
            gtk_widget_set_size_request( $rec->{scrollbar}, 16, int $h );
            my $vfixed = $self->_fixed_for( $rec->{surface}, { scroll_id => $rec->{scroll_id} } );
            gtk_fixed_move( $vfixed, $rec->{scrollbar}, ( $x // 0 ) + ( $w // 0 ) - 16, ( $y // 0 ) + 0.0 ) if $vfixed;
        }
        if ( $rec->{kind} eq 'scroll_view' && $rec->{inner_fixed} && $rec->{node} ) {
            gtk_widget_set_size_request( $rec->{inner_fixed}, int( $rec->{node}->content_w // 0 ), int( $rec->{node}->content_h // 0 ) );
            my $hadj = $rec->{hadj};
            my $vadj = $rec->{vadj};
            if ( $hadj && $vadj ) {
                $suppress_events = 1;
                gtk_adjustment_set_page_size( $hadj, $pw );
                gtk_adjustment_set_page_size( $vadj, $ph );
                gtk_adjustment_set_upper( $hadj, int( $rec->{node}->content_w // 0 ) );
                gtk_adjustment_set_upper( $vadj, int( $rec->{node}->content_h // 0 ) );
                $suppress_events = 0;
            }
        }
        gtk_widget_queue_draw( $rec->{widget} ) if $rec->{kind} eq 'canvas';
        return 1;
    }

    method _place_scrollbars ($id) {
        my $rec = $registry->{$id} or return 1;
        return 1 unless $rec->{kind} eq 'scroll_view' && $rec->{inner_fixed} && $rec->{node};
        my $node = $rec->{node};
        gtk_widget_set_size_request( $rec->{inner_fixed}, int( $node->content_w // 0 ), int( $node->content_h // 0 ) );
        if ( $rec->{hadj} && $rec->{vadj} ) {
            $suppress_events = 1;
            gtk_adjustment_set_upper( $rec->{hadj}, int( $node->content_w // 0 ) );
            gtk_adjustment_set_upper( $rec->{vadj}, int( $node->content_h // 0 ) );
            gtk_adjustment_set_page_size( $rec->{hadj}, int( $node->bw // 0 ) );
            gtk_adjustment_set_page_size( $rec->{vadj}, int( $node->bh // 0 ) );
            $suppress_events = 0;
        }
        return 1;
    }

    method _apply_scroll ($id) {
        my $rec = $registry->{$id} or return 1;
        return 1 unless $rec->{kind} eq 'scroll_view';
        $suppress_events = 1;
        gtk_adjustment_set_value( $rec->{hadj}, 0 + ( $rec->{node}->scroll_x // 0 ) ) if $rec->{hadj};
        gtk_adjustment_set_value( $rec->{vadj}, 0 + ( $rec->{node}->scroll_y // 0 ) ) if $rec->{vadj};
        $suppress_events = 0;
        return 1;
    }

    method destroy_widget ($id) {
        my $rec = delete $registry->{$id} or return 1;
        if ( $rec->{widget} ) {
            delete $by_widget->{ $self->_widget_key( $rec->{widget} ) };
            if ( $rec->{kind} eq 'window' ) {
                gtk_window_destroy( $rec->{widget} );
            }
            else {
                my $fixed = $self->_fixed_for( $rec->{surface}, { scroll_id => $rec->{scroll_id} } );
                gtk_fixed_remove( $fixed, $rec->{widget} ) if $fixed;
                if ( $rec->{scrollbar} ) {
                    gtk_fixed_remove( $fixed, $rec->{scrollbar} ) if $fixed;
                }
            }
        }
        return 1;
    }

    # Layout coordinates are client coordinates. gtk_widget_get_width/height()
    # on the GtkWindow include decoration (the title bar), so measuring the
    # window itself would hand the layout extra vertical space on every resize
    # message. Measure the scrolled-window viewport instead: it is allocated
    # exactly the window's content area and, unlike the GtkFixed, its size is
    # not inflated by the size requests we set on children. Feeding a drifting
    # size back through move_widget() otherwise grows those requests again.
    method _client_size ($id) {
        my $widget = $self->_client_widget($id) or return ( 0, 0 );
        return ( gtk_widget_get_width($widget), gtk_widget_get_height($widget) );
    }

    # GTK4 has no gtk_window_set_max_size(). Enforce min/max constraints here:
    # the minimum is a real GTK size request, while the maximum is applied by
    # resizing back whenever the observed size exceeds it. $w/$h are client
    # dimensions. Returns the size the window should be reported as (the GTK
    # resize may land a frame later).
    method _constrain_window_size ( $node, $widget, $w = undef, $h = undef ) {
        return ( $w, $h ) unless $node && $widget;
        ( $w, $h ) = $self->_client_size( $node->id ) unless defined $w && defined $h;
        my $min_w = int( $node->min_w || 0 );
        my $min_h = int( $node->min_h || 0 );
        my $max_w = int( $node->max_w || 0 );
        my $max_h = int( $node->max_h || 0 );
        my ( $cw, $ch ) = ( $w, $h );
        $cw = $max_w if $max_w && $cw > $max_w;
        $ch = $max_h if $max_h && $ch > $max_h;
        $cw = $min_w if $min_w && $cw < $min_w;
        $ch = $min_h if $min_h && $ch < $min_h;
        gtk_window_set_default_size( $widget, $cw, $ch ) if $cw != $w || $ch != $h;
        return ( $cw, $ch );
    }

    method sync_window_bounds ($vtree) {
        my $id = $vtree->id;
        return 1 unless $self->_surface_widget($id);
        my ( $w, $h ) = $self->_client_size($id);
        $vtree->set_bounds( 0, 0, $w, $h ) if $w > 0 && $h > 0;
        return 1;
    }

    # Wait for an async GTK dialog to finish. The dialog's GAsyncReadyCallback
    # resolves a Future from inside the main GMainContext pump; parking here
    # keeps the public $driver->show_* contract synchronous (as on Win32)
    # without blocking the app's fiber scheduler.
    method _await_dialog ($future) {
        return $future->await;
    }

    method show_message_box (%args) {
        my $message = '' . ( $args{message} // '' );
        my $type    = $args{type} // 'ok';
        my ( @labels, $cancel );
        if    ( $type eq 'ok_cancel' )     { @labels = ( 'OK', 'Cancel' ); $cancel = 1 }
        elsif ( $type eq 'yes_no' )        { @labels = ( 'Yes', 'No' ); }
        elsif ( $type eq 'yes_no_cancel' ) { @labels = ( 'Yes', 'No', 'Cancel' ); $cancel = 2 }
        else                               { @labels = ('OK') }
        my $future = Acme::Parataxis::Future->new;
        my $dlg    = gtk_alert_dialog_new('');
        gtk_alert_dialog_set_message( $dlg, $message );
        gtk_alert_dialog_set_buttons( $dlg, \@labels );
        gtk_alert_dialog_set_default_button( $dlg, 0 );
        gtk_alert_dialog_set_cancel_button( $dlg, $cancel ) if defined $cancel;
        my $cb;
        $cb = sub ( $src, $res, $data ) {
            my $idx = eval { gtk_alert_dialog_choose_finish( $dlg, $res, undef ) };
            $idx = 0 if $@ || !defined $idx;
            my $choice
                = $type eq 'yes_no'      ? ( $idx == 0 ? 'yes' : 'no' ) :
                $type eq 'yes_no_cancel' ? ( $idx == 0 ? 'yes' : $idx == 1 ? 'no' : 'cancel' ) :
                $type eq 'ok_cancel'     ? ( $idx == 0 ? 'ok'  : 'cancel' ) :
                'ok';
            $future->set_result($choice);
            @$dialog_callbacks = grep { "$_" ne "$cb" } @$dialog_callbacks;
        };
        push @$dialog_callbacks, $cb;
        gtk_alert_dialog_choose( $dlg, $main_window, undef, $cb, undef );
        return $self->_await_dialog($future);
    }
    method show_file_open_dialog (%args) { return $self->_show_file_dialog( \%args, 1 ) }
    method show_file_save_dialog (%args) { return $self->_show_file_dialog( \%args, 0 ) }

    method _show_file_dialog ( $args, $is_open ) {
        my $future = Acme::Parataxis::Future->new;
        my $dlg    = gtk_file_dialog_new();
        gtk_file_dialog_set_title( $dlg, '' . ( $args->{title} // ( $is_open ? 'Open File' : 'Save File' ) ) );
        gtk_file_dialog_set_initial_name( $dlg, '' . $args->{initial_name} ) if defined $args->{initial_name};
        my $cb;
        $cb = sub ( $src, $res, $data ) {
            my $path = '';
            my $file = eval { $is_open ? gtk_file_dialog_open_finish( $dlg, $res, undef ) : gtk_file_dialog_save_finish( $dlg, $res, undef ); };
            if ( !$@ && $file ) {
                $path = g_file_get_path($file) // '';
                g_object_unref($file);
            }
            $future->set_result($path);
            @$dialog_callbacks = grep { "$_" ne "$cb" } @$dialog_callbacks;
        };
        push @$dialog_callbacks, $cb;
        if ($is_open) {
            gtk_file_dialog_open( $dlg, $main_window, undef, $cb, undef );
        }
        else {
            gtk_file_dialog_save( $dlg, $main_window, undef, $cb, undef );
        }
        return $self->_await_dialog($future);
    }

    method measure_text ($text) {
        my $cr   = Uji::Draw::GTK4::measurement_context();
        my $draw = Uji::Draw::GTK4->new( cr => $cr, w => 0, h => 0 );
        my @size = $draw->measure_text( '' . ( $text // '' ) );
        Uji::Draw::GTK4::release_measurement_context($cr);
        return @size;
    }
    method uses_dark_mode () {0}

    method poll_events () {
        $self->_ensure_gtk;
        while ( g_main_context_iteration( $context, 0 ) ) { }
        for my $id ( keys %$surfaces ) {
            my $widget = $surfaces->{$id}{widget} or next;
            my ( $w, $h ) = $self->_client_size($id);
            next if $w < 1 || $h < 1;
            my $node = $surfaces->{$id}{node};
            ( $w, $h ) = $self->_constrain_window_size( $node, $widget, $w, $h );
            my $last = $last_size->{$id};
            if ( !$last || $last->{w} != $w || $last->{h} != $h ) {
                $last_size->{$id} = { w => $w, h => $h };
                $node->set_bounds( 0, 0, $w, $h )                     if $node;
                $channel->put( { type => 'RESIZE', surface => $id } ) if $channel;
                my $cb = $self->_get_resize_handler;
                $cb->( $id, $w, $h ) if $cb;
            }
            my $active = gtk_window_is_active($widget) ? 1 : 0;
            my $was    = $last_active->{$id} // 0;
            if ( $active != $was ) {
                $last_active->{$id} = $active;
                if ($channel) {
                    $channel->put(
                        $active ? { type => 'FOCUS', surface => $id, focus_id => $id } : { type => 'BLUR', surface => $id, blur_id => $id } );
                }
            }
        }
        return 1;
    }
};
1;

=pod

=encoding utf-8

=head1 NAME

Uji::Driver::GTK4 - GTK4 platform driver

=head1 DESCRIPTION

This driver realizes the portable node tree with GTK4 widgets and paints canvas nodes through L<Uji::Draw::GTK4>.
Supported nodes include top-level windows, labels, buttons, single-line and multi-line text inputs, password fields,
sliders, checkboxes, toggle switches, radio groups, list views, canvas surfaces, menu bars, and the structural layout
containers. Text measurement, absolute layout, pointer input, resize, focus, and close requests are also handled.

Context menus are advertised as a capability. A right-click on a button or a list view resolves the portable
C<context_menu> descriptor and presents it in a C<GtkPopover>. For list views the right-clicked row is hit-tested and
becomes the callback target; static item arrays and legacy C<Menu> node trees are also accepted. One-argument C<sub
($target)> and two-argument C<sub ($indices, $rows)> callback signatures are both supported without spurious arity
errors.

Native menu bars use C<GtkPopoverMenuBar> backed by a C<GMenu> model, with each actionable leaf registered as a
C<GSimpleAction> in an action group inserted on the toplevel window. Native dialogs use the asynchronous
C<GtkAlertDialog> and C<GtkFileDialog> APIs, presented through the driver's main-context pump and awaited with a
Parataxis Future so C<Uji::Cmd>'s synchronous call contract is preserved.

Capabilities are conservative: optional widgets and platform services are not advertised until they are implemented.
See L<Uji::Driver/capabilities>.

=head2 Limitations

GTK4 removed C<gtk_window_set_keep_above()> and does not expose a portable always-on-top API. The C<topmost> window
property is therefore a no-op on this backend; it is fully supported on Win32. Platform-specific X11 or Wayland shell
protocols could provide it, but the driver deliberately avoids binding to a single display server.

Labels are rendered without ellipsization. The layout assigns explicit sizes and the scrolled viewport is independent
of child requisitions, so a label's natural text width does not grow the toplevel. Text that exceeds its allocation is
clipped rather than shown with an ellipsis.

Window C<min_w>/C<min_h> constraints are applied as a GTK size request, and clearing them resets the request so the
window can shrink again. GTK4 has no maximum-size API, so C<max_w>/C<max_h> are enforced by resizing the window back
whenever an observed size exceeds them; the clamp is applied on the next event poll rather than by the window manager
itself.

Resize messages report the size of the scrolled-window viewport that hosts the C<GtkFixed>, not the C<GtkWindow>
widget: the latter includes the title bar, and treating it as client height makes every relayout hand the children a
little more space, which in turn grows the toplevel in a feedback loop. The C<GtkScrolledWindow> uses
C<GTK_POLICY_ALWAYS> with both scrollbars hidden via C<gtk_widget_set_visible()>: policy NEVER would let child
requisitions drive the toplevel's minimum size again, while ALWAYS makes the viewport independent of its content and
the hidden scrollbars remove them from allocation entirely. When a menu bar is present, the scrolled window lives in a
vertical C<GtkBox> beneath it and expands to fill the remaining area; measuring the viewport (rather than the
C<GtkFixed>) keeps the size fed back to the layout stable as children are moved and resized.

=cut
