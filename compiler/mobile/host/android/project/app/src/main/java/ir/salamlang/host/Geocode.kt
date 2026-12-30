package ir.salamlang.host

import android.location.Address
import android.location.Geocoder
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale

// The system geocoder. Calls block, so they run on the program's thread.
object Geocode {
    @JvmStatic
    fun available(): Boolean = Geocoder.isPresent()

    @JvmStatic
    @Suppress("DEPRECATION")
    fun search(query: String, limit: Int, language: String): String =
        ask(language) { it.getFromLocationName(query, limit) }

    @JvmStatic
    @Suppress("DEPRECATION")
    fun reverse(latitude: Double, longitude: Double, language: String): String =
        ask(language) { it.getFromLocation(latitude, longitude, 1) }

    private fun ask(language: String, call: (Geocoder) -> List<Address>?): String {
        val a = Host.activity ?: return "!the app is not running"
        if (!Geocoder.isPresent()) return "!this device has no geocoder"
        return try {
            val locale = if (language.isEmpty() || android.os.Build.VERSION.SDK_INT < 21) Locale.getDefault() else Locale.forLanguageTag(language)
            list(call(Geocoder(a, locale)) ?: emptyList())
        } catch (e: Exception) {
            "!" + (e.message ?: "the geocoder failed")
        }
    }

    private fun list(found: List<Address>): String {
        val out = JSONArray()
        for (p in found) {
            if (!p.hasLatitude() || !p.hasLongitude()) continue
            val lines = (0..p.maxAddressLineIndex).mapNotNull { p.getAddressLine(it) }.joinToString(", ")
            val address = JSONObject()
                .put("house_number", p.subThoroughfare ?: "")
                .put("road", p.thoroughfare ?: "")
                .put("city", p.locality ?: "")
                .put("state", p.adminArea ?: "")
                .put("country", p.countryName ?: "")
                .put("country_code", (p.countryCode ?: "").lowercase(Locale.ROOT))
                .put("postcode", p.postalCode ?: "")
            out.put(
                JSONObject()
                    .put("display_name", lines.ifEmpty { p.featureName ?: "" })
                    .put("lat", p.latitude.toString())
                    .put("lon", p.longitude.toString())
                    .put("address", address),
            )
        }
        return out.toString()
    }
}
