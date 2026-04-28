### AlertWave - Sound Awareness
AI-powered accessibility and sensory alerts.
Hear the unseen. AlertWave turns critical environmental sounds into immediate visual and physical notifications, keeping you safe and aware wherever you go.

---

## App Description

AlertWave is a revolutionary accessibility and safety application designed specifically for the deaf and hard-of-hearing community. By harnessing the power of advanced, on-device Machine Learning (TensorFlow Lite), AlertWave acts as your digital ears. It continuously listens for critical environmental sounds and instantly translates them into haptic feedback (vibrations) and visual cues (camera flash).

Whether you are waiting for a knock at the door, navigating city streets with car horns, or keeping an ear out for a baby crying, AlertWave ensures you never miss a crucial moment.

### How It Works
AlertWave uses your device's microphone to capture audio in real-time. Our custom AI engine processes this audio locally on your device, identifying specific sound signatures and calculating their proximity (Very Close, Nearby, or Distant). When a target sound is detected, the app immediately triggers your chosen hardware alerts. 

Because processing happens on your device, your raw audio is never recorded or sent to the cloud, ensuring total privacy.

### Key Features

* **Intelligent Sound Recognition:** Actively detects high-priority sounds including Car Horns, Baby Cries, Door Knocks, Clapping, and Speech.
* **Hardware-Level Alerts:** Customize your feedback with heavy vibration patterns and LED camera flash pulses to ensure you notice the alert even if your phone is in your pocket.
* **Proximity Estimation:** Advanced volume analysis (RMS) calculates whether a sound is Distant, Nearby, or Very Close, adding vital context to your alerts.
* **Background Monitoring:** AlertWave continues to protect you even when the app is minimized or your screen is locked, utilizing a highly optimized background service.
* **Emergency SOS System:** A built-in safety feature that silently dispatches an email containing your exact GPS coordinates and recent sound logs to a trusted emergency contact with a single tap.
* **Alert History & Log:** Review a detailed timeline of detected sounds and their proximity. You retain full control over your data and can clear your history at any time.

---

## Privacy & Data Handling

* **Microphone Access:** Required strictly for real-time local audio processing. Raw audio data is processed through an on-device neural network (YAMNet) and is immediately discarded. **No raw audio is ever recorded, stored, or transmitted to our servers.**
* **Location Access:** Accessed solely when the user manually triggers the Emergency SOS feature. Coordinates are generated locally and embedded into the emergency email payload. Location data is not tracked or stored by the developer.
* **Data Collection (Supabase):** The app stores non-sensitive user preferences (e.g., flash/vibration toggles, selected sound filters) and a text-based log of historical alerts (e.g., "Car horn detected at 2:00 PM"). Users have the ability to permanently delete their account and all associated data directly from the Preferences menu.
* **Camera/Flashlight Access:** Utilized strictly to trigger the LED flash for visual alerts.

---

## Technical Overview

* **Machine Learning:** Utilizes `tflite_flutter` with the YAMNet model to classify 521 audio classes, mapped dynamically to 5 core user-facing categories via a fuzzy-matching algorithm.
* **Background Execution:** Powered by `flutter_background_service`, maintaining an active headless task and persistent lock-screen notification to keep the microphone active.
* **Authentication & Database:** Secure user sessions, profile management, and history logging handled via Supabase Auth and PostgreSQL.
* **Hardware Integrations:** Uses `vibration` for haptic feedback, `torch_light` for visual cues, and `geolocator` for SOS mapping.

---

## APK URL
https://drive.google.com/file/d/1kg2vYTWtGBCc6-6_WhLIwTYTvgC8SWka/view?usp=sharing

## Copyright
© 2026 AlertWave Accessibility Solutions