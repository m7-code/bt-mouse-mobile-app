package com.example.bt_mouse

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.*
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

@SuppressLint("MissingPermission")
class MainActivity : FlutterActivity() {
    private val channelName = "bt_mouse"
    private var hid: BluetoothHidDevice? = null
    private var host: BluetoothDevice? = null

    // Standard 3-button mouse + wheel: [buttons, x, y, wheel]
    private val descriptor = intArrayOf(
        0x05, 0x01, 0x09, 0x02, 0xA1, 0x01, 0x09, 0x01, 0xA1, 0x00,
        0x05, 0x09, 0x19, 0x01, 0x29, 0x03, 0x15, 0x00, 0x25, 0x01,
        0x95, 0x03, 0x75, 0x01, 0x81, 0x02, 0x95, 0x01, 0x75, 0x05,
        0x81, 0x03, 0x05, 0x01, 0x09, 0x30, 0x09, 0x31, 0x09, 0x38,
        0x15, 0x81, 0x25, 0x7F, 0x75, 0x08, 0x95, 0x03, 0x81, 0x06,
        0xC0, 0xC0
    ).map { it.toByte() }.toByteArray()

    private val callback = object : BluetoothHidDevice.Callback() {
        override fun onAppStatusChanged(pluggedDevice: BluetoothDevice?, registered: Boolean) {
            if (registered && pluggedDevice != null) host = pluggedDevice
        }

        override fun onConnectionStateChanged(device: BluetoothDevice?, state: Int) {
            if (state == BluetoothProfile.STATE_CONNECTED) host = device
            else if (state == BluetoothProfile.STATE_DISCONNECTED && device == host) host = null
        }
    }

    private val listener = object : BluetoothProfile.ServiceListener {
        override fun onServiceConnected(profile: Int, proxy: BluetoothProfile) {
            if (profile == BluetoothProfile.HID_DEVICE) {
                hid = proxy as BluetoothHidDevice
                val sdp = BluetoothHidDeviceAppSdpSettings(
                    "BT Mouse", "Phone mouse", "M7",
                    BluetoothHidDevice.SUBCLASS1_MOUSE, descriptor
                )
                hid?.registerApp(sdp, null, null, Executors.newSingleThreadExecutor(), callback)
            }
        }
        override fun onServiceDisconnected(profile: Int) { hid = null; host = null }
    }

    private fun hasPermission(): Boolean =
        Build.VERSION.SDK_INT < 31 ||
            checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (!hasPermission()) requestPermissions(arrayOf(Manifest.permission.BLUETOOTH_CONNECT), 1)
    }

    private fun send(buttons: Int, dx: Int, dy: Int, wheel: Int): Boolean {
        val d = host ?: hid?.connectedDevices?.firstOrNull() ?: return false
        val report = byteArrayOf(
            buttons.toByte(),
            dx.coerceIn(-127, 127).toByte(),
            dy.coerceIn(-127, 127).toByte(),
            wheel.coerceIn(-127, 127).toByte()
        )
        return hid?.sendReport(d, 0, report) ?: false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "init" -> {
                        if (!hasPermission()) { result.success(false); return@setMethodCallHandler }
                        val adapter = BluetoothAdapter.getDefaultAdapter()
                        if (hid == null) adapter?.getProfileProxy(this, listener, BluetoothProfile.HID_DEVICE)
                        result.success(true)
                    }
                    "bonded" -> {
                        val list = BluetoothAdapter.getDefaultAdapter()?.bondedDevices
                            ?.map { mapOf("name" to (it.name ?: "Unknown"), "address" to it.address) }
                            ?: emptyList()
                        result.success(list)
                    }
                    "connect" -> {
                        val addr = call.argument<String>("address")
                        val dev = BluetoothAdapter.getDefaultAdapter()?.bondedDevices?.firstOrNull { it.address == addr }
                        result.success(if (dev != null) hid?.connect(dev) ?: false else false)
                    }
                    "status" -> result.success(host != null || (hid?.connectedDevices?.isNotEmpty() == true))
                    "move" -> result.success(send(0, call.argument<Int>("dx") ?: 0,
                        call.argument<Int>("dy") ?: 0, call.argument<Int>("wheel") ?: 0))
                    "click" -> {
                        val b = call.argument<Int>("button") ?: 1
                        send(b, 0, 0, 0)
                        send(0, 0, 0, 0)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}