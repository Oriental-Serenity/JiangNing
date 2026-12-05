#include "icon_extractor.h"

#include <windows.h>
#include <wincodec.h>
#include <shobjidl.h>
#include <wrl/client.h>

#include <algorithm>

using Microsoft::WRL::ComPtr;

namespace {

// HBITMAP -> PNG 字节（通过 WIC 编码，保留 alpha 通道）
std::vector<uint8_t> HBitmapToPng(HBITMAP hBitmap) {
  std::vector<uint8_t> result;
  if (!hBitmap) {
    return result;
  }

  ComPtr<IWICImagingFactory> factory;
  HRESULT hr = CoCreateInstance(
      CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER,
      IID_PPV_ARGS(&factory));
  if (FAILED(hr)) {
    return result;
  }

  // HBITMAP -> WIC Bitmap（保留 alpha）
  ComPtr<IWICBitmap> bitmap;
  hr = factory->CreateBitmapFromHBITMAP(hBitmap, nullptr,
                                        WICBitmapUseAlpha, &bitmap);
  if (FAILED(hr)) {
    return result;
  }

  // 创建基于 HGLOBAL 的内存流（自动释放）
  ComPtr<IStream> stream;
  hr = CreateStreamOnHGlobal(nullptr, TRUE, &stream);
  if (FAILED(hr)) {
    return result;
  }

  // 创建 PNG 编码器
  ComPtr<IWICBitmapEncoder> encoder;
  hr = factory->CreateEncoder(GUID_ContainerFormatPng, nullptr, &encoder);
  if (FAILED(hr)) {
    return result;
  }

  hr = encoder->Initialize(stream.Get(), WICBitmapEncoderNoCache);
  if (FAILED(hr)) {
    return result;
  }

  ComPtr<IWICBitmapFrameEncode> frame;
  ComPtr<IPropertyBag2> property_bag;
  hr = encoder->CreateNewFrame(&frame, &property_bag);
  if (FAILED(hr)) {
    return result;
  }

  // property_bag 可为空，直接传 nullptr 初始化
  hr = frame->Initialize(nullptr);
  if (FAILED(hr)) {
    return result;
  }

  UINT width = 0;
  UINT height = 0;
  bitmap->GetSize(&width, &height);

  hr = frame->SetSize(width, height);
  if (SUCCEEDED(hr)) {
    WICPixelFormatGUID format = GUID_WICPixelFormat32bppBGRA;
    hr = frame->SetPixelFormat(&format);
  }

  if (SUCCEEDED(hr)) {
    hr = frame->WriteSource(bitmap.Get(), nullptr);
  }

  if (SUCCEEDED(hr)) {
    hr = frame->Commit();
  }
  if (SUCCEEDED(hr)) {
    hr = encoder->Commit();
  }

  if (FAILED(hr)) {
    return result;
  }

  // 从内存流读取 PNG 字节
  HGLOBAL hGlobal = nullptr;
  hr = GetHGlobalFromStream(stream.Get(), &hGlobal);
  if (FAILED(hr) || !hGlobal) {
    return result;
  }

  const SIZE_T size = GlobalSize(hGlobal);
  if (size == 0) {
    return result;
  }

  void* data = GlobalLock(hGlobal);
  if (!data) {
    return result;
  }

  const auto* bytes = static_cast<const uint8_t*>(data);
  result.assign(bytes, bytes + size);
  GlobalUnlock(hGlobal);

  return result;
}

}  // namespace

namespace icon_extractor {

std::vector<uint8_t> GetExeIconPng(const std::wstring& path, int size) {
  std::vector<uint8_t> result;

  // 钳制尺寸到合理范围
  size = std::clamp(size, 16, 1024);

  ComPtr<IShellItem> shell_item;
  HRESULT hr = SHCreateItemFromParsingName(
      path.c_str(), nullptr, IID_PPV_ARGS(&shell_item));
  if (FAILED(hr)) {
    return result;
  }

  ComPtr<IShellItemImageFactory> image_factory;
  hr = shell_item.As(&image_factory);
  if (FAILED(hr)) {
    return result;
  }

  SIZE requested_size{};
  requested_size.cx = size;
  requested_size.cy = size;

  // SIIGBF_ICONONLY：仅获取图标，不获取缩略图/预览
  // SIIGBF_RESIZETOFIT：缩放到请求尺寸
  HBITMAP hBitmap = nullptr;
  hr = image_factory->GetImage(
      requested_size,
      SIIGBF_ICONONLY | SIIGBF_RESIZETOFIT,
      &hBitmap);

  if (SUCCEEDED(hr) && hBitmap) {
    result = HBitmapToPng(hBitmap);
    DeleteObject(hBitmap);
  }

  return result;
}

}  // namespace icon_extractor
