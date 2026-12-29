# Changelog

## 1.6.0

* Ruby 3.3+ is now required. If you're using Ruby 3.2, please use version
  1.5.0 of this gem.
* Lookups are faster, especially in `MODE_FILE` and the default `MODE_AUTO`.
* A read at or past the end of the database file in `MODE_FILE` or
  `MODE_AUTO` now raises `InvalidDatabaseError`. Before, it raised
  `EOFError` if the Ruby provided `File#pread`.
* An extended type byte of 0 in the data section now raises
  `InvalidDatabaseError`. Before, it decoded as a map.
* `MODE_PARAM_IS_BUFFER` now accepts a buffer that is not binary. Before,
  opening the database failed.

## 1.5.0 (2026-09-10)

* Fixed two denial-of-service issues in the decoder. A crafted database could
  nest data-section pointers to shared targets so that decoding one record
  cost exponential time and memory from a small file, or point many times at
  one large string or bytes value so that a record with few values
  materialized gigabytes. The decoder now bounds each record it decodes and
  the metadata decoded when a database is opened. A database that exceeds a
  limit raises `InvalidDatabaseError`. The limits are:
  * 65,536 decoded values, as the MaxMind DB specification recommends.
  * 512 levels of nesting, as the specification recommends. This also stops
    pointer cycles.
  * 2 MiB of string, bytes, and integer payload. The specification leaves this
    limit to the reader. 2 MiB matches libmaxminddb.
* The decoder limits can be changed with the new `max_values`,
  `max_payload_bytes`, and `max_depth` options to `MaxMind::DB.new`.
* Pointers that target other pointers are now rejected as invalid, as required
  by the MaxMind DB specification.
* Lookups are faster. The decoder allocates fewer strings and dispatches on the
  data type with a jump table. GeoLite City lookups in memory mode on CRuby
  3.4 are about 18% faster than in 1.4.0.
* Unnecessary files were removed from the published .gem.

## 1.4.0 (2025-11-20)

* Ruby 3.2+ is now required. If you're using Ruby 3.0 or 3.1, please use
  version 1.3.2 of this gem.

## 1.3.2 (2025-04-03)

* Re-release to fix a release script problem. There are no code changes.

## 1.3.1 (2025-04-03)

* Re-release to fix a release script problem. There are no code changes.

## 1.3.0 (2025-04-03)

* Ruby 3.0+ is now required. If you're using Ruby 2.5, 2.6, or 2.7, please
  use version 1.2.0 of this gem.

## 1.2.0 (2023-11-22)

* Ruby 2.4 is no longer supported. If you're using Ruby 2.4, please use
  version 1.1.1 of this gem.
* `Object#respond_to?` is no longer called on every read. Pull request by
  Jean byroot Boussier. GitHub #65.
* The `get` and `get_prefix_length` methods now accept the IP addresses as
  `IPAddr` objects. Strings are still accepted too. Pull request by Eddie
  Lebow. GitHub #69.

## 1.1.1 (2020-06-23)

* Fixed the memory reader's inspect method to no longer attempt to modify a
  frozen string. Pull request by Tietew. GitHub #35.

## 1.1.0 (2020-01-08)

* The method `get_with_prefix_length` was added. This method returns both
  the record and the network prefix length associated with the record in
  the database.
* Simplified a check for whether to return early in the decoder. Pull
  request by Ivan Palamarchuk. GitHub #12.
* Support for Ruby 2.3 was dropped since it is now end of life.

## 1.0.0 (2019-01-04)

* We no longer include the database's buffer in inspect output. This avoids
  showing excessive output when creating a memory reader in irb. Reported
  by Wojciech Wnętrzak. GitHub #6.

## 1.0.0.beta (2018-12-24)

* Initial implementation.
