add_rules("mode.debug", "mode.release")
set_languages("cxxlatest")
set_warnings("all", "error")

if is_mode("debug") then
	add_cxxflags("-Wold-style-cast", "-Wshadow", "-Wswitch", "-Wsign-conversion")
	add_rules("plugin.compile_commands.autoupdate")
end

add_requires("boost", {
	system = false,
	configs = {
		filesystem = false,
		cmake = false
	}
})

target("iplist")
	set_kind("binary")
	add_files("src/*.cpp")
	add_packages("boost")
