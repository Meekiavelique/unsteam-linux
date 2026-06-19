CC := x86_64-w64-mingw32-gcc
CFLAGS := -O2 -mwindows

all: build/steam.exe build/unsteam_launcher.exe

build:
	mkdir -p build

build/steam.exe: src/steam_stub.c | build
	$(CC) $(CFLAGS) $< -o $@

build/unsteam_launcher.exe: src/unsteam_launcher.c | build
	$(CC) $(CFLAGS) $< -o $@

clean:
	rm -rf build

.PHONY: all clean
