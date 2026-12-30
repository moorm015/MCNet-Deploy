# Package inventory at ac75c7b

All roles use CORE and NETWORK. The server adds SERVER. Other roles add CLIENT. TEST adds TESTS. Specialised clients add the package matching their role. Generic roles follow DEFAULT. A file with several tags needs any one.

| Source | Destination | Tags |
|---|---|---|
| startup.lua | startup | CORE |
| kernel/boot.lua | kernel/boot.lua | CORE |
| kernel/app_manager.lua | kernel/app_manager.lua | CORE |
| services/ui/theme.lua | services/ui/theme.lua | CORE |
| services/ui/layout.lua | services/ui/layout.lua | CORE |
| services/ui/logos.lua | services/ui/logos.lua | CORE |
| services/ui/ui.lua | services/ui/ui.lua | CORE |
| services/ui/loading.lua | services/ui/loading.lua | CORE |
| services/ui/menu.lua | services/ui/menu.lua | CORE |
| services/system/settings.lua | services/system/settings.lua | CORE |
| services/system/device_config.lua | services/system/device_config.lua | CORE |
| services/system/diagnostics.lua | services/system/diagnostics.lua | CORE |
| applications/system/console.lua | applications/system/console.lua | CORE |
| applications/roles/generic.lua | applications/roles/generic.lua | CORE |
| services/system/store.lua | services/system/store.lua | CORE |
| services/trains/interlocking.lua | services/trains/interlocking.lua | TESTS |
| tests/trains/interlocking_test.lua | tests/trains/interlocking_test.lua | TESTS |
| services/trains/dispatch.lua | services/trains/dispatch.lua | TESTS |
| tests/trains/dispatch_test.lua | tests/trains/dispatch_test.lua | TESTS |
| services/system/bench.lua | services/system/bench.lua | TESTS |
| tests/system/bench_test.lua | tests/system/bench_test.lua | TESTS |
| services/system/profile.lua | services/system/profile.lua | CORE |
| services/communications/packet.lua | services/communications/packet.lua | NETWORK |
| services/communications/frame.lua | services/communications/frame.lua | NETWORK |
| services/communications/network_config.lua | services/communications/network_config.lua | NETWORK |
| services/communications/routing.lua | services/communications/routing.lua | NETWORK |
| services/communications/network.lua | services/communications/network.lua | NETWORK |
| services/communications/core_config.lua | services/communications/core_config.lua | NETWORK |
| services/communications/contacts.lua | services/communications/contacts.lua | NETWORK |
| services/communications/messaging.lua | services/communications/messaging.lua | NETWORK |
| drivers/modem.lua | drivers/modem.lua | NETWORK |
| services/communications/core_client.lua | services/communications/core_client.lua | CLIENT |
| services/communications/core_server.lua | services/communications/core_server.lua | SERVER, TESTS |
| services/archive/archive_manager.lua | services/archive/archive_manager.lua | SERVER |
| applications/roles/server.lua | applications/roles/server.lua | SERVER |
| services/system/idle_manager.lua | services/system/idle_manager.lua | PDA |
| applications/roles/pda.lua | applications/roles/pda.lua | PDA |
| applications/roles/tower.lua | applications/roles/tower.lua | TOWER |
| services/system/display_config.lua | services/system/display_config.lua | DISPLAY, TESTS |
| services/ui/pixel.lua | services/ui/pixel.lua | DISPLAY |
| services/trains/rail_config.lua | services/trains/rail_config.lua | DISPLAY, STATION |
| services/trains/network_map.lua | services/trains/network_map.lua | DISPLAY |
| services/trains/line_map.lua | services/trains/line_map.lua | DISPLAY |
| services/trains/banner.lua | services/trains/banner.lua | DISPLAY |
| services/trains/timetable.lua | services/trains/timetable.lua | DISPLAY, STATION |
| applications/roles/display.lua | applications/roles/display.lua | DISPLAY |
| services/trains/station_config.lua | services/trains/station_config.lua | STATION, TESTS |
| services/trains/platform_controller.lua | services/trains/platform_controller.lua | STATION, TESTS |
| services/trains/station_controller.lua | services/trains/station_controller.lua | STATION, TESTS |
| services/trains/block_controller.lua | services/trains/block_controller.lua | TESTS |
| services/trains/infrastructure.lua | services/trains/infrastructure.lua | TESTS |
| applications/roles/station.lua | applications/roles/station.lua | STATION |
| applications/roles/archive_reader.lua | applications/roles/archive_reader.lua | ARCHIVE |
| tests/communications/packet_test.lua | tests/communications/packet_test.lua | TESTS |
| tests/communications/frame_test.lua | tests/communications/frame_test.lua | TESTS |
| tests/communications/routing_test.lua | tests/communications/routing_test.lua | TESTS |
| tests/communications/messaging_test.lua | tests/communications/messaging_test.lua | TESTS |
| tests/communications/network_test.lua | tests/communications/network_test.lua | TESTS |
| tests/communications/mesh_test.lua | tests/communications/mesh_test.lua | TESTS |
| tests/communications/core_services_test.lua | tests/communications/core_services_test.lua | TESTS |
| tests/communications/contacts_test.lua | tests/communications/contacts_test.lua | TESTS |
| tests/trains/platform_controller_test.lua | tests/trains/platform_controller_test.lua | TESTS |
| tests/trains/station_controller_test.lua | tests/trains/station_controller_test.lua | TESTS |
| tests/trains/block_controller_test.lua | tests/trains/block_controller_test.lua | TESTS |
| tests/trains/infrastructure_test.lua | tests/trains/infrastructure_test.lua | TESTS |
| tests/drivers/modem_test.lua | tests/drivers/modem_test.lua | TESTS |
| tests/system/device_config_test.lua | tests/system/device_config_test.lua | TESTS |
| tests/system/display_config_test.lua | tests/system/display_config_test.lua | TESTS |
| tests/ui/layout_test.lua | tests/ui/layout_test.lua | TESTS |
