package ir.soundify.soundify

import com.ryanheise.audioservice.AudioServiceFragmentActivity

// AudioServiceFragmentActivity:
//  - is a FragmentActivity  -> required by local_auth (biometric prompt)
//  - wires audio_service    -> required by just_audio_background (notification / lock screen)
class MainActivity : AudioServiceFragmentActivity()
