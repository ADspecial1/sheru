# G7 Hindi GPS voice (scripts/gps_voice.gd): calm in-car navigator. NEW ids gps_* only.
# Reuses vo_trailer.py's take pipeline: 3 seeds per line → art/vo_takes/<id>/take<n>.ogg, median length kept.
#   ~/Tools/parler-venv/bin/python tools/vo_gps.py [ids…]
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vo_trailer  # noqa: E402

vo_trailer.CAST["gps"] = ("Divya speaks calmly and clearly in a pleasant, friendly voice at a moderate pace, like a car navigation "
                          "assistant. The recording is very clear and close-up with no background noise.", 1.0, None)
HI = {
    "gps_left": ("gps", "आगे से बाएँ मुड़िए।"),
    "gps_right": ("gps", "आगे से दाएँ मुड़िए।"),
    "gps_straight": ("gps", "सीधा चलते रहिए।"),
    "gps_arrive": ("gps", "आप पहुँच गए हैं।"),
    "gps_uturn": ("gps", "ग़लत रास्ता! यू-टर्न लीजिए।"),
}

if __name__ == "__main__":
    for k in HI:   # never overwrite a shipped clip
        assert not os.path.exists(os.path.join(vo_trailer.OUT, k + ".ogg")) or k in sys.argv, "exists: " + k
    vo_trailer.HI = HI
    vo_trailer.main()
