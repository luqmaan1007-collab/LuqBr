#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shlobj.h>
#include <string>
#include <vector>

static bool write_resource(const wchar_t* name, const wchar_t* filename, const std::wstring& directory) {
    HRSRC resource = FindResourceW(nullptr, name, RT_RCDATA);
    if (!resource) return false;
    HGLOBAL loaded = LoadResource(nullptr, resource);
    if (!loaded) return false;
    const DWORD size = SizeofResource(nullptr, resource);
    const void* data = LockResource(loaded);
    if (!data || size == 0) return false;
    const std::wstring path = directory + L"\\" + filename;
    HANDLE file = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) return false;
    DWORD written = 0;
    const BOOL ok = WriteFile(file, data, size, &written, nullptr);
    CloseHandle(file);
    return ok && written == size;
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int) {
    PWSTR localAppData = nullptr;
    if (FAILED(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr, &localAppData))) {
        MessageBoxW(nullptr, L"Could not locate Local AppData.", L"Lino", MB_ICONERROR);
        return 1;
    }
    std::wstring directory = std::wstring(localAppData) + L"\\Lino\\Embedded";
    CoTaskMemFree(localAppData);
    if (!CreateDirectoryW((std::wstring(directory).substr(0, directory.find_last_of(L"\\")).c_str()), nullptr) &&
        GetLastError() != ERROR_ALREADY_EXISTS) {
        MessageBoxW(nullptr, L"Could not create Lino application data folder.", L"Lino", MB_ICONERROR);
        return 1;
    }
    if (!CreateDirectoryW(directory.c_str(), nullptr) && GetLastError() != ERROR_ALREADY_EXISTS) {
        MessageBoxW(nullptr, L"Could not prepare Lino runtime folder.", L"Lino", MB_ICONERROR);
        return 1;
    }
    if (!write_resource(L"LINO_STUDIO", L"LinoStudio.exe", directory) ||
        !write_resource(L"LINO_PLAYER", L"LinoPlayer.exe", directory)) {
        MessageBoxW(nullptr, L"The embedded Lino components could not be extracted. Re-download Lino and try again.", L"Lino", MB_ICONERROR);
        return 1;
    }
    const std::wstring studio = directory + L"\\LinoStudio.exe";
    std::wstring command = L"\"" + studio + L"\"";
    STARTUPINFOW startup{};
    startup.cb = sizeof(startup);
    PROCESS_INFORMATION process{};
    if (!CreateProcessW(studio.c_str(), command.data(), nullptr, nullptr, FALSE, 0, nullptr, directory.c_str(), &startup, &process)) {
        MessageBoxW(nullptr, L"Lino Studio could not be started.", L"Lino", MB_ICONERROR);
        return 1;
    }
    CloseHandle(process.hThread);
    CloseHandle(process.hProcess);
    return 0;
}
