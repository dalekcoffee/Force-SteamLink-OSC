# How it works

Resonite already knows how to receive eye/face tracking in the Steam Link OSC format (the
`SteamLinkOSC_Driver`, listening on UDP **9000**). But it only ever starts that receiver when
it thinks a **real Steam Link or Oculus** headset is connected. Internally the gate is:

```csharp
// FrooxEngine.VR_Manager.HandleHeadsetState
if (state.connectionType == HeadsetConnection.WirelessSteamLink
    || state.headsetModel.Contains("oculus", ...))
{
    Input.RegisterInputDriver(new SteamLinkOSC_Driver());
}
```

Under **WiVRn + xrizer**, your headset reports as a generic HMD (`connection=Wired`, no
`"oculus"` in the model), so that branch never runs, the receiver never binds 9000, and no
tracking can arrive.

**This mod registers `SteamLinkOSC_Driver` itself** — at the exact same point the stock code
would — so the receiver binds regardless of the detected headset. Then **Edrakon** reads the
Quest Pro's eye/face tracking from OpenXR and streams it to 9000 in the Steam Link format the
receiver expects.

```
Quest Pro ──WiVRn──> OpenXR ──> Edrakon ──OSC /sl/...──> 127.0.0.1:9000
                                                              │
                          ForceSteamLinkOSC mod opens this ───┘  ──> your avatar's face/eyes
```

The mod is deliberately tiny: a single Harmony postfix on `VR_Manager.HandleHeadsetState`
that registers the driver once per input session (and stays out of the way if a real Steam
Link / Oculus headset is present, so it never double-registers).
