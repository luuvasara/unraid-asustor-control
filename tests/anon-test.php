<?php
/* The report's anonymiser (include/ac-anon.php) against the example AS6706T of tests/mkserver.sh (kit/render/hwfx host
 * asustor-as6706t: four SATA drives, two NVMe). Every drive serial must be known from what the server has even without
 * Unraid's state files: NVMe in sysfs device/serial; SATA (no such attribute) in VPD page 0x80 and udev's database.
 * The truth is the host's lsblk.json. Run: php tests/anon-test.php <server dir> */
$K = $argv[1];
require __DIR__ . '/../src/usr/local/emhttp/plugins/asustor-control/include/ac-anon.php';
require __DIR__ . '/../kit/render/hwfx/lib/hwfx.php';
$fail = 0;
$is = function (string $what, $got, $want) use (&$fail) {
  if ($got === $want) echo "ok   $what\n"; else { echo "FAIL $what: got " . json_encode($got) . ', want ' . json_encode($want) . "\n"; $fail = 1; }
};
$sn = []; foreach (hwfx_json(__DIR__ . '/../kit/render/hwfx/hosts/asustor-as6706t', 'lsblk')['blockdevices'] as $b) if (($b['serial'] ?? '') !== '' && $b['tran'] !== 'usb') $sn[$b['kname']] = $b['serial'];
$known = function () use ($K) { return acs_anon_known(['disks_ini' => "$K/none", 'devs_ini' => "$K/none", 'block' => "$K/sys/block", 'udevdata' => "$K/run/udev/data",
  'usbdev' => "$K/none", 'dmi' => "$K/none", 'hostname' => "$K/none", 'passwd' => "$K/none", 'bylabel' => "$K/none"]); };
$k = $known();
$is('without disks.ini/devs.ini every drive serial is known (' . count($sn) . ' drives)', array_values(array_diff($sn, $k['serial'])), []);
$line = implode(' ', $sn);
$is('a report line with every serial keeps none', array_values(array_filter($sn, function ($s) use ($line, $k) { return strpos(acs_anonymise($line, $k)[0], $s) !== false; })), []);
$sata = array_keys(array_filter($sn, function ($s, $kn) { return strpos($kn, 'sd') === 0; }, ARRAY_FILTER_USE_BOTH));
foreach ($sata as $kn) @unlink(realpath("$K/sys/block/$kn/device") . '/vpd_pg80');
$is('without vpd_pg80: the SATA serials from udev ID_SERIAL_SHORT', array_values(array_diff(array_intersect_key($sn, array_flip($sata)), $known()['serial'])), []);
exit($fail);
