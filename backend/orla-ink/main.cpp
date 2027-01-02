// SPDX-License-Identifier: GPL-3.0-or-later
// Scale estimator and recognition settings informed by Bob Beckett's
// plasma-keyboard src/handwriting/writepadrecognizer.cpp (b735f46, GPL-3.0).
#include <algorithm>
#include <charconv>
#include <cmath>
#include <iostream>
#include <memory>
#include <sstream>
#include <stdexcept>
#include <system_error>
#include <vector>
#include "utf8.h"
#include <InkWrapper.h>
#include <RecognizerWrapper.h>
#include <langid.h>

namespace {
struct Point { double x, y; };
using Stroke = std::vector<Point>;

// One line of writing, in WritePad's Linux sample CSV format.
std::vector<Stroke> readLine() {
    std::vector<Stroke> strokes;
    bool start = true;
    std::string row;
    for (int n = 1; std::getline(std::cin, row); ++n) {
        if (n > 32768) throw std::runtime_error("too many points");
        if (n == 1 && (row == "X, Y" || row == "X, Y\r")) continue;
        std::istringstream input(row);
        Point p;
        char comma, extra;
        if (!(input >> p.x >> comma >> p.y) || comma != ',' || input >> extra ||
            !std::isfinite(p.x) || !std::isfinite(p.y))
            throw std::runtime_error("invalid CSV row " + std::to_string(n));
        if (p.x == -1 && p.y == -1) {
            start = true;
            continue;
        }
        if (start) strokes.emplace_back();
        start = false;
        strokes.back().push_back(p);
    }
    if (strokes.empty()) throw std::runtime_error("no ink");
    return strokes;
}

void populate(INK_DATA_PTR ink, const std::vector<Stroke>& strokes, int targetHeight) {
    std::vector<double> ys;
    double left = strokes.front().front().x;
    for (const auto& stroke : strokes) {
        for (auto p : stroke) {
            left = std::min(left, p.x);
            ys.push_back(p.y);
        }
    }
    std::sort(ys.begin(), ys.end());
    const auto trim = ys.size() / 10;
    double height = ys[ys.size() - 1 - trim] - ys[trim];
    if (height < 0.001) height = ys.back() - ys.front();
    if (height < 0.001) throw std::runtime_error("no vertical extent");
    const double scale = targetHeight / height;
    for (const auto& stroke : strokes) {
        int id = INK_AddEmptyStroke(ink, 3, 0);
        if (id < 0) throw std::runtime_error("cannot allocate stroke");
        for (auto p : stroke) {
            double x = (p.x - left) * scale, y = (p.y - ys.front()) * scale;
            if (!(x <= 32767 && y <= 32767)) throw std::runtime_error("ink out of range");
            INK_AddPixelToStroke(ink, id, x, y, 127);
        }
    }
}

} // namespace

int main(int argc, char** argv) try {
    const std::string locale = argc > 1 ? argv[1] : "pt-BR";
    int targetHeight = 50;
    if (argc > 2) {
        const std::string value = argv[2];
        const auto [end, error] = std::from_chars(
            value.data(), value.data() + value.size(), targetHeight);
        if (value.empty() || error != std::errc() || end != value.data() + value.size() ||
            targetHeight < 20 || targetHeight > 100)
            throw std::runtime_error("height must be an integer from 20 to 100");
    }
    if (argc > 3 || (locale != "pt-BR" && locale != "en-US"))
        throw std::runtime_error("usage: orla-ink [pt-BR|en-US [height]] < line.csv");
    auto strokes = readLine();
    const bool pt = locale == "pt-BR";
    const int language = pt ? LANGUAGE_PORTUGUESEB : LANGUAGE_ENGLISH;
    const char* path = pt ? DICT_DIR "/Brazilian.dct" : DICT_DIR "/English.dct";
    int flags = 0;
    auto release = [](RECOGNIZER_PTR r) { HWR_FreeRecognizer(r, nullptr, nullptr, nullptr); };
    std::unique_ptr<std::remove_pointer_t<RECOGNIZER_PTR>, decltype(release)> recognizer(
        HWR_InitRecognizer(path, nullptr, nullptr, nullptr, language, &flags), release);
    auto r = recognizer.get();
    if (!r || HWR_GetLanguageID(r) != language || !(flags & FLAG_MAINDICT))
        throw std::runtime_error("failed to load " + locale + " dictionary");
    HWR_SetRecognitionFlags(r, HWR_GetRecognitionFlags(r) | FLAG_MAINDICT |
                            FLAG_ANALYZER | FLAG_CORRECTOR | FLAG_SMOOTHSTROKES);
    std::unique_ptr<std::remove_pointer_t<INK_DATA_PTR>, decltype(&INK_FreeData)> ink(
        INK_InitData(), INK_FreeData);
    if (!ink) throw std::runtime_error("cannot allocate ink");
    populate(ink.get(), strokes, targetHeight);
    HWR_Reset(r);
    // Synchronous, top-left origin, chronological strokes (including late accents).
    auto text = utf8(HWR_RecognizeInkData(r, ink.get(), 0, -1, true, false, false, false));
    const auto first = text.find_first_not_of(" \t\r\n");
    if (first == std::string::npos) throw std::runtime_error("no recognition result");
    text = text.substr(first, text.find_last_not_of(" \t\r\n") - first + 1);
    std::cout << text << '\n';
    return 0;
} catch (const std::exception& e) {
    std::cerr << "orla-ink: " << e.what() << '\n';
    return 1;
}
