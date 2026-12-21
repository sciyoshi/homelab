{
  services.home-assistant.config = {
    # Load automations saved by the UI from the writable state directory.
    automation = "!include automations.yaml";
    "automation managed" = [
      {
        id = "desk_knob_toggle_lamps";
        alias = "Desk Knob: toggle Floor Lamp, Asano Lamp and Glow";
        # Remove the outlet from ZHA's Office Lights group first: direct Zigbee
        # control would race the state snapshot used by this automation.
        triggers =
          map
            (command: {
              trigger = "event";
              event_type = "zha_event";
              event_data = {
                device_ieee = "8c:65:a3:ff:fe:ba:75:5b";
                endpoint_id = 1;
                cluster_id = 6;
                inherit command;
              };
            })
            [
              "toggle" # Command mode, when routed to the coordinator.
              "remote_button_short_press" # Event mode.
            ];
        variables.lamps = [
          "light.office_floor_lamp"
          "light.kajplats_e12_cws_globe_800lm"
          "light.jar_0_fe6e"
        ];
        actions = [
          {
            # Decide once for all three lights, including mixed on/off states.
            action = "{{ 'light.turn_off' if expand(lamps) | selectattr('state', 'eq', 'on') | list | count > 0 else 'light.turn_on' }}";
            target.entity_id = "{{ lamps }}";
          }
        ];
        mode = "single";
      }
      {
        id = "living_room_covers_open_after_morning_golden_hour";
        alias = "Open Living Room covers after morning golden hour";
        triggers = [
          {
            trigger = "sun.golden_hour_ended";
            options.period = "morning";
          }
        ];
        actions = [
          {
            action = "cover.open_cover";
            # Resolve the area by name so its internal ID need not be hardcoded.
            target.area_id = "{{ area_id('Living Room') }}";
          }
        ];
        mode = "single";
      }
      {
        id = "living_room_covers_close_at_evening_golden_hour";
        alias = "Close Living Room covers at evening golden hour";
        triggers = [
          {
            trigger = "sun.golden_hour_started";
            options.period = "evening";
          }
        ];
        actions = [
          {
            action = "cover.close_cover";
            target.area_id = "{{ area_id('Living Room') }}";
          }
        ];
        mode = "single";
      }
    ];
  };
}
