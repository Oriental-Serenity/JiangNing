#ifndef RUNNER_ICON_EXTRACTOR_H_
#define RUNNER_ICON_EXTRACTOR_H_

#include <cstdint>
#include <string>
#include <vector>

// Windows 可执行文件图标提取器
// 通过 IShellItemImageFactory 获取系统提供的高清图标，
// 再用 Windows Imaging Component (WIC) 编码为 PNG 字节。
namespace icon_extractor {

// 从 exe / dll / .lnk 路径提取图标并编码为 PNG。
// path: 目标文件路径（UTF-16），支持 .exe、.dll、.lnk 等 Shell 可识别项。
// size: 请求图标边长（像素），内部会钳制到 [16, 1024]，默认 256。
// 返回 PNG 字节流；失败返回空 vector。
std::vector<uint8_t> GetExeIconPng(const std::wstring& path, int size);

}  // namespace icon_extractor

#endif  // RUNNER_ICON_EXTRACTOR_H_
