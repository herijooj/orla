// SPDX-License-Identifier: GPL-3.0-or-later
#include "utf8.h"

int main() {
    const gunichar2 word[] = {'a', 0xe7, 0xe3, 'o', 0};
    if (utf8(word) != "ação") return 1;
    const gunichar2 broken[] = {0xdc00, 0};
    try {
        utf8(broken);
        return 1;
    } catch (const std::runtime_error&) {
        return 0;
    }
}
