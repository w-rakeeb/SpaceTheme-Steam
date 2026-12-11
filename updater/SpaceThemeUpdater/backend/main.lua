local millennium = require("millennium")
local ffi = require("ffi")

if ffi.os == "Windows" then
    ffi.cdef[[
        typedef struct {
            uint32_t cb;
            void *reserved, *desktop, *title;
            uint32_t x, y, xSize, ySize, xCount, yCount, fill, flags;
            uint16_t show, reservedSize;
            void *reservedData, *input, *output, *error;
        } SpaceThemeStartupInfo;
        typedef struct {
            void *process, *thread;
            uint32_t processId, threadId;
        } SpaceThemeProcessInfo;
        int __stdcall MultiByteToWideChar(uint32_t codePage, uint32_t flags,
            const char* source, int length, uint16_t* destination, int count);
        uint32_t __stdcall GetSystemDirectoryW(uint16_t* destination, uint32_t count);
        int __stdcall CreateProcessW(const uint16_t* application, uint16_t* commandLine,
            void* processAttributes, void* threadAttributes, int inheritHandles, uint32_t flags,
            void* environment, const uint16_t* directory, SpaceThemeStartupInfo* startup,
            SpaceThemeProcessInfo* process);
        int __stdcall CloseHandle(void* handle);
    ]]
end

function OpenSpaceThemeUpdater()
    if ffi.os ~= "Windows" then return false end
    local root = ffi.new("uint16_t[32768]")
    local length = ffi.C.GetSystemDirectoryW(root, 32768)
    local suffix = "\\WindowsPowerShell\\v1.0\\powershell.exe"
    if length == 0 or length + #suffix >= 32768 then return false end
    for index = 1, #suffix do root[length + index - 1] = suffix:byte(index) end

    local script = millennium.steam_path() .. "/millennium/themes/Steam/UpdateWindow.ps1"
    local command = 'powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "' .. script .. '"'
    local capacity = #command + 1
    local arguments = ffi.new("uint16_t[?]", capacity)
    if ffi.C.MultiByteToWideChar(65001, 8, command, -1, arguments, capacity) == 0 then return false end

    local startup = ffi.new("SpaceThemeStartupInfo")
    startup.cb = ffi.sizeof(startup)
    local process = ffi.new("SpaceThemeProcessInfo")
    -- CREATE_NO_WINDOW keeps the console hidden while the updater shows its own dialog.
    if ffi.C.CreateProcessW(root, arguments, nil, nil, 0, 0x08000000, nil, nil, startup, process) == 0 then
        return false
    end
    ffi.C.CloseHandle(process.thread)
    ffi.C.CloseHandle(process.process)
    return true
end

return { on_load = function() millennium.ready() end }
