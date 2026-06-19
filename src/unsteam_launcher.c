 // the installer renames the real unsteam_loader64.exe to unsteam_loader64_real.exe and
 // installs THIS as unsteam_loader64.exe, so your existing steam shortcut runs it with no edits
 // it forces steam.exe to load native (so our persistent steam_stub runs instead of proton's
 // builtin stub that exits immediately), starts the stub in the same wine session so unsteam can see it
 // then launches the real loader (unsteam_loader64_real.exe) and waits for it

 // * Build (Linux):  x86_64-w64-mingw32-gcc -O2 -mwindows unsteam_launcher.c -o unsteam_launcher.exe


#include <windows.h>

static HANDLE spawn(const char *cmd) {
    STARTUPINFOA si; PROCESS_INFORMATION pi;
    ZeroMemory(&si, sizeof si); si.cb = sizeof si;
    ZeroMemory(&pi, sizeof pi);
    char buf[1100]; lstrcpynA(buf, cmd, sizeof buf);
    if (!CreateProcessA(NULL, buf, NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi))
        return NULL;
    CloseHandle(pi.hThread);
    return pi.hProcess;
}

int WINAPI WinMain(HINSTANCE h, HINSTANCE hp, LPSTR cmd, int show) {
    /* directory this launcher lives in (the game's ...\Binaries\Win64) */
    char dir[1024]; GetModuleFileNameA(NULL, dir, sizeof dir);
    char *bs = dir; for (char *p = dir; *p; ++p) if (*p == '\\') bs = p; *bs = 0;

    SetEnvironmentVariableA("WINEDLLOVERRIDES", "steam.exe=n");

    char stub[1200]; wsprintfA(stub, "%s\\steam.exe", dir);
    spawn(stub);
    Sleep(3000);   /* give the stub time to register before unsteam checks */

    char ldr[1200]; wsprintfA(ldr, "%s\\unsteam_loader64_real.exe", dir);
    HANDLE g = spawn(ldr);
    if (g) WaitForSingleObject(g, INFINITE);
    return 0;
}
