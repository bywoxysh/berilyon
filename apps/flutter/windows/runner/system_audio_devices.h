#ifndef RUNNER_SYSTEM_AUDIO_DEVICES_H_
#define RUNNER_SYSTEM_AUDIO_DEVICES_H_

#include <windows.h>
#include <mmdeviceapi.h>
#include <flutter/encodable_value.h>

#include "utils.h"

// COM is initialized by wWinMain on the platform thread.
inline flutter::EncodableMap GetSystemAudioDevices() {
  flutter::EncodableMap devices;
  IMMDeviceEnumerator* enumerator = nullptr;
  if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr,
                              CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(&enumerator)))) {
    return devices;
  }
  for (const auto flow : {eCapture, eRender}) {
    IMMDevice* endpoint = nullptr;
    if (SUCCEEDED(enumerator->GetDefaultAudioEndpoint(flow, eConsole, &endpoint))) {
      LPWSTR id = nullptr;
      if (SUCCEEDED(endpoint->GetId(&id))) {
        devices[flutter::EncodableValue(flow == eCapture ? "microphone" : "speaker")] =
            flutter::EncodableValue(Utf8FromUtf16(id));
        CoTaskMemFree(id);
      }
      endpoint->Release();
    }
  }
  enumerator->Release();
  return devices;
}

#endif  // RUNNER_SYSTEM_AUDIO_DEVICES_H_
