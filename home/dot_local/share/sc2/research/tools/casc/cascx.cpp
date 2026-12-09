// cascx <storage> list <mask> | cascx <storage> get <mask> <outdir>
#include "CascLib.h"
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include <sys/stat.h>
int main(int argc, char **argv) {
    if (argc < 4) return 2;
    HANDLE h;
    if (!CascOpenStorage(argv[1], 0, &h)) { fprintf(stderr, "open failed %d\n", GetCascError()); return 1; }
    CASC_FIND_DATA fd; HANDLE f = CascFindFirstFile(h, argv[3], &fd, NULL);
    if (!f) { fprintf(stderr, "no match\n"); return 1; }
    bool get = !strcmp(argv[2], "get");
    do {
        if (!get) { printf("%s\n", fd.szFileName); continue; }
        HANDLE hf;
        if (!CascOpenFile(h, fd.szFileName, 0, CASC_OPEN_BY_NAME, &hf)) continue;
        std::string name = fd.szFileName; for (auto &c : name) if (c == '\\' || c == '/') c = '_';
        std::string out = std::string(argv[4]) + "/" + name;
        FILE *o = fopen(out.c_str(), "wb"); char buf[65536]; DWORD n;
        while (CascReadFile(hf, buf, sizeof buf, &n) && n) fwrite(buf, 1, n, o);
        fclose(o); CascCloseFile(hf);
    } while (CascFindNextFile(f, &fd));
    CascFindClose(f); CascCloseStorage(h);
}
