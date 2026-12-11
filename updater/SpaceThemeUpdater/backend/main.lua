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
            SpaceThemeStartupInfo startup;
            void *attributes;
        } SpaceThemeStartupInfoEx;
        typedef struct {
            void *process, *thread;
            uint32_t processId, threadId;
        } SpaceThemeProcessInfo;
        int __stdcall MultiByteToWideChar(uint32_t codePage, uint32_t flags,
            const char* source, int length, uint16_t* destination, int count);
        uint32_t __stdcall GetSystemDirectoryW(uint16_t* destination, uint32_t count);
        void* __stdcall GetShellWindow(void);
        uint32_t __stdcall GetWindowThreadProcessId(void* window, uint32_t* processId);
        void* __stdcall OpenProcess(uint32_t access, int inheritHandle, uint32_t processId);
        int __stdcall InitializeProcThreadAttributeList(void* list, uint32_t count, uint32_t flags, size_t* size);
        int __stdcall UpdateProcThreadAttribute(void* list, uint32_t flags, uintptr_t id,
            void* value, size_t size, void* previous, size_t* returned);
        void __stdcall DeleteProcThreadAttributeList(void* list);
        int __stdcall CreateProcessW(const uint16_t* application, uint16_t* commandLine,
            void* processAttributes, void* threadAttributes, int inheritHandles, uint32_t flags,
            void* environment, const uint16_t* directory, SpaceThemeStartupInfoEx* startup,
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

    -- Millennium terminates the Lua host's process group when Steam exits.
    local user32 = ffi.load("user32")
    local shellPid = ffi.new("uint32_t[1]")
    user32.GetWindowThreadProcessId(user32.GetShellWindow(), shellPid)
    if shellPid[0] == 0 then return false end
    local shell = ffi.new("void*[1]", ffi.C.OpenProcess(0x0080, 0, shellPid[0])) -- PROCESS_CREATE_PROCESS
    if shell[0] == nil then return false end
    local size = ffi.new("size_t[1]")
    ffi.C.InitializeProcThreadAttributeList(nil, 1, 0, size)
    if size[0] == 0 then
        ffi.C.CloseHandle(shell[0])
        return false
    end
    local attributes = ffi.new("uint8_t[?]", tonumber(size[0]))
    if ffi.C.InitializeProcThreadAttributeList(attributes, 1, 0, size) == 0 then
        ffi.C.CloseHandle(shell[0])
        return false
    end

    local startup = ffi.new("SpaceThemeStartupInfoEx")
    startup.startup.cb = ffi.sizeof(startup)
    startup.attributes = attributes
    local process = ffi.new("SpaceThemeProcessInfo")
    local created = ffi.C.UpdateProcThreadAttribute(attributes, 0, 0x00020000, shell, ffi.sizeof(shell), nil, nil) ~= 0
        and ffi.C.CreateProcessW(root, arguments, nil, nil, 0, 0x08080000, nil, nil, startup, process) ~= 0
    ffi.C.DeleteProcThreadAttributeList(attributes)
    ffi.C.CloseHandle(shell[0])
    if not created then return false end
    ffi.C.CloseHandle(process.thread)
    ffi.C.CloseHandle(process.process)
    return true
end

return { on_load = function() millennium.ready() end }
