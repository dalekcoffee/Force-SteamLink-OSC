using System;
using System.Runtime.CompilerServices;
using FrooxEngine;
using HarmonyLib;
using Renderite.Shared;
using ResoniteModLoader;

namespace ForceSteamLinkOSC;

// Resonite only spins up its Steam Link OSC receiver (UDP, default 9000) when it
// believes a real Steam Link / Oculus headset is connected. Under WiVRn (via xrizer)
// the headset reports as a generic HMD, so FrooxEngine.VR_Manager.HandleHeadsetState
// never registers SteamLinkOSC_Driver and the port is never bound.
//
// This mod registers that driver itself, exactly where the genuine code would, so the
// receiver binds regardless of the detected headset. Tools that emit Steam Link-format
// OSC (e.g. Edrakon) then have something listening on 9000.
public class ForceSteamLinkOSC : ResoniteMod
{
    public override string Name => "ForceSteamLinkOSC";
    public override string Author => "Dalek";
    public override string Version => "1.1.0";
    public override string Link => "https://github.com/dalekcoffee/Force-SteamLink-OSC";

    public override void OnEngineInit()
    {
        try
        {
            new Harmony("dev.dalek.ForceSteamLinkOSC").PatchAll();
            Msg("ForceSteamLinkOSC: Harmony patches applied.");
        }
        catch (Exception ex)
        {
            // If a future FrooxEngine update renames VR_Manager / HandleHeadsetState the
            // patch can't apply. Log it clearly instead of throwing a raw stack trace;
            // RML keeps other mods loading regardless.
            Error("ForceSteamLinkOSC: failed to apply Harmony patches; the Steam Link OSC "
                + "receiver will NOT be force-started. The patch target may have changed in a "
                + "Resonite update. " + ex);
        }
    }
}

[HarmonyPatch(typeof(VR_Manager), "HandleHeadsetState")]
internal static class VR_Manager_HandleHeadsetState_Patch
{
    // Register exactly once per InputInterface lifetime. Keying off the instance (rather
    // than a process-wide bool) means that if VR is torn down and rebuilt within one
    // session we re-register on the fresh InputInterface instead of silently doing nothing.
    // ConditionalWeakTable holds no strong reference, so old InputInterfaces can still GC.
    private static readonly ConditionalWeakTable<InputInterface, object> _handled = new();

    private static void Postfix(VR_Manager __instance, HeadsetState state)
    {
        try
        {
            InputInterface input = __instance?.Input;
            if (input == null || state == null)
                return;

            if (_handled.TryGetValue(input, out _))
                return;

            // Mirror the stock gate so we don't double-register when a real Steam Link /
            // Oculus headset already triggered registration on this same call.
            bool stockAlreadyRegistered =
                state.connectionType == HeadsetConnection.WirelessSteamLink
                || (state.headsetModel != null
                    && state.headsetModel.Contains("oculus", StringComparison.InvariantCultureIgnoreCase));

            if (!stockAlreadyRegistered)
            {
                input.RegisterInputDriver(new SteamLinkOSC_Driver());
                ResoniteMod.Msg(
                    $"ForceSteamLinkOSC: registered SteamLinkOSC_Driver (model='{state.headsetModel}', " +
                    $"connection={state.connectionType}). OSC receiver should now bind on the configured Steam Link port.");
            }
            else
            {
                ResoniteMod.Msg("ForceSteamLinkOSC: stock code already registered SteamLinkOSC_Driver; skipping.");
            }

            _handled.AddOrUpdate(input, new object());
        }
        catch (Exception ex)
        {
            ResoniteMod.Error("ForceSteamLinkOSC: exception while registering SteamLinkOSC_Driver: " + ex);
        }
    }
}
