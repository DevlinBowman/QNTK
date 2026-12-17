// Fork append-only sequences by sharing fixed-size pages. A branch detaches only the page it changes.
#pragma once
#include <memory>
#include <algorithm>
#include <vector>

namespace strata {
template<class T> class Archive {
    static constexpr size_t width = 64;
    using Page = std::vector<T>;
    std::vector<std::shared_ptr<Page>> pages;
    size_t length = 0;

    Page &edit(size_t page) {
        auto &p = pages.at(page);
        if (p.use_count()!=1) {
            auto copy = std::make_shared<Page>();
            copy->reserve(width);
            const auto count=std::min(width,length-page*width);
            for (size_t i=0;i<count;++i) copy->push_back((*p)[i]);
            p = std::move(copy);
        }
        const auto count=std::min(width,length-page*width);
        while (p->size()>count) p->pop_back();
        return *p;
    }
public:
    struct Iterator {
        Archive &rows;
        size_t index;
        bool operator!=(const Iterator &end) const { return index != end.index; }
        void operator++() { ++index; }
        T &operator*() const { return rows[index]; }
    };
    Iterator begin() { return {*this,0}; }
    Iterator end() { return {*this,length}; }
    void clear() { pages.clear(); length=0; }
    size_t size() const { return length; }
    bool empty() const { return length == 0; }
    const T &operator[](size_t i) const { return (*pages[i/width])[i%width]; }
    T &operator[](size_t i) { return edit(i/width)[i%width]; }
    const T &at(size_t i) const { return pages.at(i/width)->at(i%width); }
    T &at(size_t i) { return edit(i/width).at(i%width); }
    T &front() { return (*this)[0]; }
    T &back() { return (*this)[length-1]; }
    const T &back() const { return (*this)[length-1]; }

    template<class... A> void emplace_back(A&&... args) {
        if (length % width == 0) {
            auto page = std::make_shared<Page>();
            page->reserve(width);
            page->emplace_back(std::forward<A>(args)...);
            pages.push_back(std::move(page));
        } else edit(length/width).emplace_back(std::forward<A>(args)...);
        ++length;
    }
    void push_back(T item) { emplace_back(std::move(item)); }
    void pop_back() {
        if (length%width == 1) pages.pop_back();
        else if (pages.back().use_count()==1) edit((length-1)/width).pop_back();
        --length;
    }
    // The bidirectional checkpoint codec accepts mutable references even when writing.
    template<class Writer> void encode(Writer emit) const {
        for (size_t i=0; i<length; ++i) emit((*pages[i/width])[i%width]);
    }
    size_t shared() const {
        size_t rows = 0;
        for (size_t i=0; i<pages.size(); ++i) if (pages[i].use_count()!=1) rows+=std::min(width,length-i*width);
        return rows;
    }
};
}
