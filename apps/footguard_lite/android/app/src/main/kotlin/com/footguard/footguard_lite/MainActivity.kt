package com.footguard.footguard_lite

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.opencv.android.OpenCVLoader
import org.opencv.core.Core
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.core.MatOfByte
import org.opencv.core.MatOfDouble
import org.opencv.core.Rect
import org.opencv.core.Scalar
import org.opencv.core.Size
import org.opencv.dnn.Dnn
import org.opencv.dnn.Net
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc
import java.io.File
import java.util.concurrent.Executors

/** The OpenCV side of the app: photo checks and on-device model inference. */
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var net: Net? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "footguard").setMethodCallHandler { call, result ->
            if (call.method == "filesDir") {
                result.success(filesDir.absolutePath)
                return@setMethodCallHandler
            }
            worker.execute {
                try {
                    val value: Any? = when (call.method) {
                        "loadModel" -> {
                            check(OpenCVLoader.initLocal()) { "OpenCV did not load" }
                            net = Dnn.readNetFromONNX(MatOfByte(*(call.arguments as ByteArray)))
                            null
                        }
                        "analyse" -> analyse(call.arguments as String)
                        else -> throw IllegalArgumentException(call.method)
                    }
                    main.post { result.success(value) }
                } catch (e: Exception) {
                    main.post { result.error("vision", e.message, null) }
                }
            }
        }
    }

    private fun analyse(photo: String): Map<String, Any?> {
        // imread applies the camera's EXIF rotation.
        val full = Imgcodecs.imread(photo)
        require(!full.empty()) { "Cannot read photo" }

        // Centre square: exactly what the viewfinder showed.
        val side = minOf(full.rows(), full.cols())
        val crop = full.submat(Rect((full.cols() - side) / 2, (full.rows() - side) / 2, side, side))
        val img = Mat()
        Imgproc.resize(crop, img, Size(640.0, 640.0), 0.0, 0.0, Imgproc.INTER_AREA)
        val out = File(cacheDir, "scan_${System.currentTimeMillis()}.jpg").absolutePath
        Imgcodecs.imwrite(out, img)
        val pixels = 640.0 * 640.0

        val gray = Mat()
        Imgproc.cvtColor(img, gray, Imgproc.COLOR_BGR2GRAY)
        val light = Core.mean(gray).`val`[0]
        val edges = Mat()
        Imgproc.Laplacian(gray, edges, CvType.CV_64F)
        val mean = MatOfDouble()
        val spread = MatOfDouble()
        Core.meanStdDev(edges, mean, spread)
        val sharp = spread.toArray()[0].let { it * it }

        val ycrcb = Mat()
        Imgproc.cvtColor(img, ycrcb, Imgproc.COLOR_BGR2YCrCb)
        val skinMask = Mat()
        Core.inRange(ycrcb, Scalar(30.0, 133.0, 77.0), Scalar(255.0, 185.0, 135.0), skinMask)
        val skin = Core.countNonZero(skinMask) / pixels

        val hsv = Mat()
        Imgproc.cvtColor(img, hsv, Imgproc.COLOR_BGR2HSV)
        val low = Mat()
        val high = Mat()
        Core.inRange(hsv, Scalar(0.0, 110.0, 50.0), Scalar(8.0, 255.0, 255.0), low)
        Core.inRange(hsv, Scalar(168.0, 90.0, 50.0), Scalar(180.0, 255.0, 255.0), high)
        val redness = (Core.countNonZero(low) + Core.countNonZero(high)) / pixels

        var score = predict(img)

        // Look at nine overlapping parts too, to find a small spot and show where.
        var best = 0.0
        var bx = 0
        var by = 0
        val part = 320
        for (y in 0..640 - part step part / 2) {
            for (x in 0..640 - part step part / 2) {
                val p = predict(img.submat(Rect(x, y, part, part)))
                if (p > best) {
                    best = p
                    bx = x
                    by = y
                }
            }
        }
        // A very sure close-up raises a quiet whole photo to "needs a check".
        if (score < 0.4 && best >= 0.9) score = 0.6

        return mapOf(
            "path" to out,
            "score" to score,
            "redness" to redness,
            "skin" to skin,
            "light" to light,
            "sharp" to sharp,
            "box" to if (score >= 0.4 && best >= 0.5) listOf(bx / 640.0, by / 640.0, part / 640.0) else null,
        )
    }

    /** Probability of "ulcer". Normalisation is built into the ONNX file. */
    private fun predict(image: Mat): Double {
        val small = Mat()
        Imgproc.resize(image, small, Size(224.0, 224.0), 0.0, 0.0, Imgproc.INTER_AREA)
        val blob = Dnn.blobFromImage(small, 1.0, Size(224.0, 224.0), Scalar(0.0, 0.0, 0.0), true, false)
        val model = checkNotNull(net) { "Model not loaded" }
        model.setInput(blob)
        return model.forward().get(0, 1)[0]
    }
}
