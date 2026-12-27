extends RefCounted
## Report system-addressable physical RAM. Android's public sysconf uses
## bionic's get_phys_pages (kernel sysinfo.totalram), independent of swap/zram.
const GIB := 1024 * 1024 * 1024

static func physical_memory() -> Dictionary:
    if OS.get_name() == "Android":
        var android_bytes := _android_physical_bytes()
        if android_bytes > 0:
            return memory_info(android_bytes, "Android Os.sysconf(_SC_PHYS_PAGES)")
        # Godot's Unix backend also reads MemTotal. Parse it directly first so
        # whitespace variants and a denied procfs read can be distinguished.
        var file := FileAccess.open("/proc/meminfo", FileAccess.READ)
        var meminfo_bytes := 0
        if file != null:
            meminfo_bytes = memtotal_bytes(file.get_line())
        return memory_info(meminfo_bytes, "Android /proc/meminfo MemTotal")
    return memory_info(int(OS.get_memory_info().get("physical", -1)), "Godot OS.get_memory_info physical")

static func _android_physical_bytes() -> int:
    if not Engine.has_singleton("JavaClassWrapper"):
        return 0
    var wrapper = Engine.get_singleton("JavaClassWrapper")
    var android_os = wrapper.wrap("android.system.Os")
    var constants = wrapper.wrap("android.system.OsConstants")
    if android_os == null or constants == null:
        return 0
    var pages = android_os.sysconf(constants._SC_PHYS_PAGES)
    if wrapper.get_exception() != null:
        return 0
    var page_size = android_os.sysconf(constants._SC_PAGESIZE)
    if wrapper.get_exception() != null:
        return 0
    return physical_page_bytes(pages, page_size)

static func physical_page_bytes(pages: Variant, page_size: Variant) -> int:
    if pages is int and page_size is int and pages > 0 and pages <= 0x7fffffffffff and page_size in [4096, 16384, 65536]:
        return pages * page_size
    return 0

static func memtotal_bytes(line: String) -> int:
    if not line.begins_with("MemTotal:"):
        return 0
    var fields := line.trim_prefix("MemTotal:").replace("\t", " ").split(" ", false)
    if fields.size() != 2 or fields[1] != "kB" or not fields[0].is_valid_int() or fields[0].length() > 15:
        return 0
    return maxi(0, int(fields[0])) * 1024

static func memory_info(bytes: int, source: String) -> Dictionary:
    return {"bytes": bytes, "source": source, "status": "available"} if bytes > 0 else {
        "bytes": null, "source": null, "status": "unavailable"}

static func gpu_kind(adapter: String) -> String:
    var name := adapter.to_lower()
    if name.is_empty():
        return "unidentified"
    for software in ["llvmpipe", "softpipe", "swiftshader", "lavapipe", "software", "dummy"]:
        if software in name:
            return "software"
    return "reported_adapter"
