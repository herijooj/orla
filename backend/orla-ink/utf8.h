// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <glib.h>
#include <memory>
#include <stdexcept>
#include <string>

// The pinned WritePad headers enable HW_RECINT_UNICODE (UTF-16).
inline std::string utf8(const gunichar2* text) {
    if (!text) return {};
    std::unique_ptr<char, decltype(&g_free)> value(
        g_utf16_to_utf8(text, -1, nullptr, nullptr, nullptr), g_free);
    if (!value) throw std::runtime_error("invalid UTF-16 from WritePad");
    return value.get();
}
