#pragma once

#include <cstddef>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

namespace bench {
struct Device {
    std::string name{"cpu"};
    int index{0};
    std::string label() const { return name + ":" + std::to_string(index); }
};

class Storage {
public:
    explicit Storage(int size) {
        if (size <= 0 || size > 65'536)
            throw std::invalid_argument("storage size out of range");
        values_.resize(static_cast<std::size_t>(size));
    }
    std::size_t size() const { return values_.size(); }
    double get(int index) const { return values_.at(static_cast<std::size_t>(index)); }
    void set(int index, double value) { values_.at(static_cast<std::size_t>(index)) = value; }

private:
    std::vector<double> values_;
};

class Tensor {
public:
    explicit Tensor(int size) : Tensor(std::make_shared<Storage>(size)) {}
    explicit Tensor(std::shared_ptr<Storage> storage) : storage_(std::move(storage)) {
        if (!storage_)
            throw std::invalid_argument("tensor requires storage");
    }
    int size() const { return static_cast<int>(storage_->size()); }
    double get(int index) const { return storage_->get(index); }
    void set(int index, double value) { storage_->set(index, value); }
    std::shared_ptr<Storage> storage() const { return storage_; }
    double sum() const {
        double total = 0;
        for (int index = 0; index < size(); ++index)
            total += get(index);
        return total;
    }

private:
    std::shared_ptr<Storage> storage_;
};

inline Tensor scale(const Tensor& tensor, double factor) {
    Tensor output(tensor.size());
    for (int index = 0; index < tensor.size(); ++index)
        output.set(index, factor * tensor.get(index));
    return output;
}

inline Tensor add(const Tensor& left, const Tensor& right) {
    if (left.size() != right.size())
        throw std::invalid_argument("tensor sizes must match");
    Tensor output(left.size());
    for (int index = 0; index < left.size(); ++index)
        output.set(index, left.get(index) + right.get(index));
    return output;
}

inline double dot(const Tensor& left, const Tensor& right) {
    if (left.size() != right.size())
        throw std::invalid_argument("tensor sizes must match");
    double total = 0;
    for (int index = 0; index < left.size(); ++index)
        total += left.get(index) * right.get(index);
    return total;
}

class Session {
public:
    Session() = default;
    Device device() const { return {}; }
    int step() { return ++steps_; }
    int steps() const { return steps_; }

private:
    int steps_{0};
};
}
