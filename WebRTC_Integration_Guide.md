# WebRTC Integration Guide for PsyConnectIOS

## Overview

This guide provides instructions for completing the WebRTC video calling integration in your PsyConnectIOS app. The basic structure and services have been implemented, but you need to add the WebRTC dependency and uncomment the WebRTC-specific code.

## What's Already Implemented

✅ **Permissions**: Camera and microphone permissions added to Info.plist  
✅ **Firebase Integration**: Already configured in your SwiftUI app  
✅ **Service Architecture**: WebRTCService, CallService, and Call models created  
✅ **UI Components**: CallView, IncomingCallView, and integration with existing views  
✅ **Firestore Signaling**: Structure for offer/answer and ICE candidate exchange  
✅ **Call Management**: Initiate, answer, reject, and end call functionality  

## Step 1: Add WebRTC Dependency

### Option A: Through Xcode (Recommended)

1. Open your project in Xcode
2. Go to **File → Add Package Dependencies**
3. Enter the URL: `https://github.com/webrtc-sdk/webrtc-ios`
4. Click **Add Package**
5. Select **WebRTC** product and click **Add Package**

### Option B: Manual Package.resolved (Alternative)

If the above doesn't work, you can try these alternative repositories:
- `https://github.com/google/webrtc-ios`
- `https://github.com/stasel/WebRTC-iOS`

## Step 2: Uncomment WebRTC Code

After adding the WebRTC dependency, you need to uncomment the WebRTC-specific code in these files:

### WebRTCService.swift

Uncomment these lines:
```swift
// import WebRTC // ← Uncomment this line

// Uncomment all the WebRTC object declarations:
// private var peerConnectionFactory: RTCPeerConnectionFactory?
// private var peerConnection: RTCPeerConnection?
// private var localVideoTrack: RTCVideoTrack?
// private var localAudioTrack: RTCAudioTrack?
// private var videoCapturer: RTCCameraVideoCapturer?

// Uncomment the RTCPeerConnectionDelegate extension at the bottom
```

### CallView.swift

Uncomment this line:
```swift
// import WebRTC // ← Uncomment this line
```

## Step 3: Update Method Signatures

In `WebRTCService.swift`, update the delegate method signatures to use actual WebRTC types:

```swift
protocol WebRTCServiceDelegate: AnyObject {
    func webRTCService(_ service: WebRTCService, didReceiveRemoteVideoTrack track: RTCVideoTrack)
    func webRTCService(_ service: WebRTCService, didReceiveRemoteAudioTrack track: RTCAudioTrack)
    func webRTCService(_ service: WebRTCService, didChangeConnectionState state: RTCIceConnectionState)
    func webRTCService(_ service: WebRTCService, didReceiveData data: Data)
}
```

## Step 4: Implement Video Rendering

In `CallView.swift`, replace the placeholder video views with actual WebRTC video rendering:

```swift
// Replace the placeholder views with:
// RTCMTLVideoView for remote video
// RTCMTLVideoView for local video (picture-in-picture)
```

## Step 5: Test the Integration

1. **Build the project** to ensure no compilation errors
2. **Test on a physical device** (WebRTC doesn't work in simulator)
3. **Test call flow**:
   - Doctor initiates call from patient list
   - Patient receives incoming call notification
   - Both parties can answer and see video
   - Call controls work (mute, video toggle, etc.)

## Step 6: Firestore Security Rules

Add these security rules to your Firestore:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Calls collection
    match /calls/{callId} {
      allow read, write: if request.auth != null && 
        (request.auth.uid in resource.data.participants);
      
      // ICE candidates subcollections
      match /{subcollection=**} {
        allow read, write: if request.auth != null && 
          (request.auth.uid in get(/databases/$(database)/documents/calls/$(callId)).data.participants);
      }
    }
  }
}
```

## Troubleshooting

### Common Issues

1. **Build Errors**: Make sure WebRTC dependency is properly added
2. **Simulator Issues**: WebRTC requires physical device for camera/microphone
3. **Permission Issues**: Ensure Info.plist permissions are correctly set
4. **Firestore Rules**: Check that security rules allow call document access

### Debug Tips

1. Check Xcode console for WebRTC logs
2. Verify Firestore documents are being created/updated
3. Test with two physical devices on different networks
4. Use STUN servers for NAT traversal

## Additional Features to Consider

1. **Push Notifications**: For incoming calls when app is backgrounded
2. **Call History**: Store completed calls in Firestore
3. **Screen Sharing**: Extend WebRTC for screen sharing
4. **Group Calls**: Support multiple participants
5. **Recording**: Add call recording functionality

## Resources

- [WebRTC iOS Documentation](https://webrtc.org/getting-started/overview)
- [Firebase + WebRTC Codelab](https://webrtc.org/getting-started/firebase-rtc-codelab)
- [WebRTC iOS SDK](https://github.com/webrtc-sdk/webrtc-ios)

## Support

If you encounter issues:
1. Check the WebRTC iOS repository issues
2. Verify your Firebase configuration
3. Test with minimal WebRTC setup first
4. Ensure proper network connectivity

---

**Note**: This implementation provides a solid foundation for WebRTC video calling. The architecture is designed to be scalable and maintainable, with clear separation of concerns between UI, business logic, and WebRTC functionality.
