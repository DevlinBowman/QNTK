// Share pending sequences with rollback points and forks until a writer needs an independent copy.
#pragma once
#include <memory>
#include <vector>

namespace strata {
template<class T, class Sequence = std::vector<T>> class Snapshot {
    std::shared_ptr<Sequence> data = std::make_shared<Sequence>();
public:
    const Sequence &read() const { return *data; }
    Sequence &edit() {
        if (data.use_count() != 1) data = std::make_shared<Sequence>(*data);
        return *data;
    }
};
}
