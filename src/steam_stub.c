 // unsteam's loader refuses to run unless it finds a live process named steam.exe
 // and cherry at the top it requires a usable steam client registration
 // on linux proton's own steam.exe and it's a builtin stub that exists immediately so the check fails 

 // it registers itself as the active steam client (HKCU\Software\Valve\Steam\ActiveProcess)
 // points steamclientdll/64 at proton's lsteamclient.dll (bridge to native steam)
 // and it stays alive forever reasserting its pid, so the loader's process check passes

 // * Build (Linux):  x86_64-w64-mingw32-gcc -O2 -mwindows steam_stub.c -o steam.exe
#include <windows.h>
#include <string.h>

static void set_sz(HKEY k, const char *name, const char *val) {
    RegSetValueExA(k, name, 0, REG_SZ, (const BYTE*)val, (DWORD)strlen(val)+1);
}

static void register_self(void) {
    HKEY k;
    if (RegCreateKeyExA(HKEY_CURRENT_USER,
            "Software\\Valve\\Steam\\ActiveProcess",
            0, NULL, 0, KEY_WRITE, NULL, &k, NULL) != ERROR_SUCCESS)
        return;
    DWORD pid = GetCurrentProcessId();
    DWORD uni = 1;
    const char *dll = "C:\\windows\\system32\\lsteamclient.dll";
    RegSetValueExA(k, "pid", 0, REG_DWORD, (const BYTE*)&pid, sizeof(pid));
    RegSetValueExA(k, "PID", 0, REG_DWORD, (const BYTE*)&pid, sizeof(pid));
    RegSetValueExA(k, "Universe", 0, REG_DWORD, (const BYTE*)&uni, sizeof(uni));
    set_sz(k, "SteamClientDll",   dll);
    set_sz(k, "SteamClientDll64", dll);
    set_sz(k, "SteamPath", "C:\\windows\\system32");
    RegCloseKey(k);
}

int WINAPI WinMain(HINSTANCE h, HINSTANCE hp, LPSTR cmd, int show) {
    for (;;) {
        register_self();   /* re-assert in case the bridge overwrites our pid */
        Sleep(1000);
    }
    return 0;
}
