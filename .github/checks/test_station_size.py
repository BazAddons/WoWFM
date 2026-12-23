from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase, main
from unittest.mock import Mock, patch

from build_stations import station_zip
from packs import check_station_size


class StationSizeTests(TestCase):
    def test_boundary(self):
        path = Mock()
        path.stat.return_value.st_size = 419_430_400
        self.assertEqual(check_station_size(path), 419_430_400)
        path.stat.return_value.st_size += 1
        with self.assertRaisesRegex(ValueError, "400 MiB station limit by 1 bytes? "):
            check_station_size(path)

    def test_archive_overhead_and_previous_build(self):
        with TemporaryDirectory() as folder:
            path = Path(folder) / "WoWFM_Test.zip"
            path.write_bytes(b"previous build")
            with patch("packs.STATION_LIMIT", 100), self.assertRaises(ValueError):
                with station_zip(path) as archive:
                    archive.writestr("Station.lua", "test")
            self.assertEqual(path.read_bytes(), b"previous build")
            self.assertEqual(list(Path(folder).iterdir()), [path])


if __name__ == "__main__":
    main()
