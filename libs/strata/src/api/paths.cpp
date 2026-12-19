// Copy advisory path findings into a caller-owned buffer after checking capacity.
#include "api/boundary.hpp"
#include "catalog/paths.hpp"
#include <algorithm>

int st_check_paths(const st_session *s, st_path_issue *out, uint32_t capacity, uint32_t *count) {
    return strata::status([&] {
        const auto &game=*strata::required(s).value.game;
        auto &size=strata::required(count);
        std::vector<st_path_issue> issues;
        size=strata::check_paths(game,out ? &issues : nullptr);
        if (!out) return;
        strata::check(capacity>=size,"small path report buffer");
        std::copy(issues.begin(),issues.end(),out);
    });
}
