use v5.40;
use experimental 'class';
use Uji::Driver;
class Uji::Driver::Cocoa v0.0.1 : isa(Uji::Driver) {    # libobjc.A.dylib (macOS Runtime)

    method capabilities () {

        # Stub: no native backend is wired up yet. Keep every opt-in off.
        return Uji::Driver::base_capabilities();
    }
};
1;
