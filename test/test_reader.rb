# frozen_string_literal: true

require 'maxmind/db'
require 'minitest/autorun'
require 'mmdb_util'

class ReaderTest < Minitest::Test
  def test_reader
    modes = [
      MaxMind::DB::MODE_FILE,
      MaxMind::DB::MODE_MEMORY,
    ]

    modes.each do |mode|
      record_sizes = [24, 28, 32]
      record_sizes.each do |record_size|
        ip_versions = [4, 6]
        ip_versions.each do |ip_version|
          filename = "test/data/test-data/MaxMind-DB-test-ipv#{ip_version}-#{record_size}.mmdb"
          reader = MaxMind::DB.new(filename, mode: mode)
          check_metadata(reader, ip_version, record_size)
          if ip_version == 4
            check_ipv4(reader, filename)
          else
            check_ipv6(reader, filename)
          end
          reader.close
        end
      end
    end
  end

  def test_reader_inspect
    modes = [
      MaxMind::DB::MODE_FILE,
      MaxMind::DB::MODE_MEMORY,
    ]

    modes.each do |mode|
      filename = 'test/data/test-data/MaxMind-DB-test-ipv4-24.mmdb'
      reader = MaxMind::DB.new(filename, mode: mode)

      assert_instance_of(String, reader.inspect)
    end
  end

  def test_get_with_prefix_len
    decoder_record = {
      'array' => [1, 2, 3],
      'boolean' => true,
      'bytes' => "\x00\x00\x00*",
      'double' => 42.123456,
      'float' => 1.100000023841858,
      'int32' => -268_435_456,
      'map' => {
        'mapX' => {
          'arrayX' => [7, 8, 9],
          'utf8_stringX' => 'hello',
        },
      },
      'uint128' => 1_329_227_995_784_915_872_903_807_060_280_344_576,
      'uint16' => 0x64,
      'uint32' => 0x10000000,
      'uint64' => 0x1000000000000000,
      'utf8_string' => 'unicode! ☯ - ♫',
    }

    tests = [{
      'ip' => '1.1.1.1',
      'file_name' => 'MaxMind-DB-test-ipv6-32.mmdb',
      'expected_prefix_length' => 8,
      'expected_record' => nil,
    }, {
      'ip' => '::1:ffff:ffff',
      'file_name' => 'MaxMind-DB-test-ipv6-24.mmdb',
      'expected_prefix_length' => 128,
      'expected_record' => {
        'ip' => '::1:ffff:ffff'
      },
    }, {
      'ip' => '::2:0:1',
      'file_name' => 'MaxMind-DB-test-ipv6-24.mmdb',
      'expected_prefix_length' => 122,
      'expected_record' => {
        'ip' => '::2:0:0'
      },
    }, {
      'ip' => '1.1.1.1',
      'file_name' => 'MaxMind-DB-test-ipv4-24.mmdb',
      'expected_prefix_length' => 32,
      'expected_record' => {
        'ip' => '1.1.1.1'
      },
    }, {
      'ip' => '1.1.1.3',
      'file_name' => 'MaxMind-DB-test-ipv4-24.mmdb',
      'expected_prefix_length' => 31,
      'expected_record' => {
        'ip' => '1.1.1.2'
      },
    }, {
      'ip' => '1.1.1.3',
      'file_name' => 'MaxMind-DB-test-decoder.mmdb',
      'expected_prefix_length' => 24,
      'expected_record' => decoder_record,
    }, {
      'ip' => '::ffff:1.1.1.128',
      'file_name' => 'MaxMind-DB-test-decoder.mmdb',
      'expected_prefix_length' => 120,
      'expected_record' => decoder_record,
    }, {
      'ip' => '::1.1.1.128',
      'file_name' => 'MaxMind-DB-test-decoder.mmdb',
      'expected_prefix_length' => 120,
      'expected_record' => decoder_record,
    }, {
      'ip' => '200.0.2.1',
      'file_name' => 'MaxMind-DB-no-ipv4-search-tree.mmdb',
      'expected_prefix_length' => 0,
      'expected_record' => '::/64',
    }, {
      'ip' => '::200.0.2.1',
      'file_name' => 'MaxMind-DB-no-ipv4-search-tree.mmdb',
      'expected_prefix_length' => 64,
      'expected_record' => '::/64',
    }, {
      'ip' => '0:0:0:0:ffff:ffff:ffff:ffff',
      'file_name' => 'MaxMind-DB-no-ipv4-search-tree.mmdb',
      'expected_prefix_length' => 64,
      'expected_record' => '::/64',
    }, {
      'ip' => 'ef00::',
      'file_name' => 'MaxMind-DB-no-ipv4-search-tree.mmdb',
      'expected_prefix_length' => 1,
      'expected_record' => nil,
    }]

    tests.each do |test|
      reader = MaxMind::DB.new("test/data/test-data/#{test['file_name']}")
      record, prefix_length = reader.get_with_prefix_length(test['ip'])

      assert_equal(test['expected_prefix_length'], prefix_length,
                   format('expected prefix_length of %d for %s in %s but got %p',
                          test['expected_prefix_length'], test['ip'],
                          test['file_name'], prefix_length))

      msg = format('expected_record for %s in %s', test['ip'], test['file_name'])
      if test['expected_record'].nil?
        assert_nil(record, msg)
      else
        assert_equal(test['expected_record'], record, msg)
      end
    end
  end

  def test_decoder
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    record = reader.get('::1.1.1.0')

    assert_equal([1, 2, 3], record['array'])
    assert(record['boolean'])
    assert_equal("\x00\x00\x00*".b, record['bytes'])
    assert_in_delta(42.123456, record['double'])
    assert_in_delta(1.1, record['float'])
    assert_equal(-268_435_456, record['int32'])
    assert_equal(
      {
        'mapX' => {
          'arrayX' => [7, 8, 9],
          'utf8_stringX' => 'hello',
        },
      },
      record['map'],
    )
    assert_equal(100, record['uint16'])
    assert_equal(268_435_456, record['uint32'])
    assert_equal(1_152_921_504_606_846_976, record['uint64'])
    assert_equal('unicode! ☯ - ♫', record['utf8_string'])
    assert_equal(1_329_227_995_784_915_872_903_807_060_280_344_576, record['uint128'])
    reader.close
  end

  def test_metadata_pointers
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-metadata-pointers.mmdb'
    )

    assert_equal('Lots of pointers in metadata', reader.metadata.database_type)
    reader.close
  end

  def test_no_ipv4_search_tree
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-no-ipv4-search-tree.mmdb'
    )

    assert_equal('::/64', reader.get('1.1.1.1'))
    assert_equal('::/64', reader.get('192.1.1.1'))
    reader.close
  end

  def test_ipv6_address_in_ipv4_database
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-ipv4-24.mmdb'
    )
    e = assert_raises ArgumentError do
      reader.get('2001::')
    end
    assert_equal(
      'Error looking up 2001::. You attempted to look up an IPv6 address in an IPv4-only database.',
      e.message,
    )
    reader.close
  end

  def test_bad_ip_parameter
    reader = MaxMind::DB.new('test/data/test-data/GeoIP2-City-Test.mmdb')
    e = assert_raises ArgumentError do
      reader.get(Object.new)
    end
    assert_equal(
      'address family must be specified', # Not great, but type is ok
      e.message,
    )
    reader.close
  end

  def test_broken_database
    reader = MaxMind::DB.new(
      'test/data/test-data/GeoIP2-City-Test-Broken-Double-Format.mmdb'
    )
    e = assert_raises MaxMind::DB::InvalidDatabaseError do
      reader.get('2001:220::')
    end
    assert_equal(
      'The MaxMind DB file\'s data section contains bad data (unknown data type or corrupt data)',
      e.message,
    )
    reader.close
  end

  LIMIT_MODES = [MaxMind::DB::MODE_FILE, MaxMind::DB::MODE_MEMORY].freeze

  def fixture(name, **)
    MaxMind::DB.new("test/data/test-data/MaxMind-DB-test-#{name}.mmdb", **)
  end

  def assert_fixture_rejected(name, message = nil, **options)
    LIMIT_MODES.each do |mode|
      reader = fixture(name, mode: mode, **options)
      error = assert_raises(MaxMind::DB::InvalidDatabaseError, "#{name} (#{mode})") do
        reader.get('1.1.1.1')
      end
      assert_equal(message, error.message, "#{name} (#{mode})") if message
      reader.close
    end
  end

  def assert_fixture_decodes(name, **options)
    LIMIT_MODES.each do |mode|
      reader = fixture(name, mode: mode, **options)

      refute_nil(reader.get('1.1.1.1'), "#{name} (#{mode})")
      reader.close
    end
  end

  def test_pointer_fan_out_is_bounded
    # Each record is a depth-40 pointer fan-out. An unprotected decoder performs
    # 2**40 leaf decodes from a few hundred bytes.
    assert_fixture_rejected('pointer-decoder-dos')
    LIMIT_MODES.each do |mode|
      reader = fixture('pointer-decoder-dos-ipv6', mode: mode)

      assert_raises(MaxMind::DB::InvalidDatabaseError, mode.to_s) { reader.get('::1') }
      reader.close
    end
  end

  def test_limit_budget_is_reset_between_lookups
    # The at-limit fixtures leave no budget to spare. If the budget lived on
    # the shared decoder instead of in each call, a second lookup on the same
    # reader would fail. The general thread test covers concurrent reader use.
    %w[decoder-value-limit decoder-payload-limit].each do |name|
      LIMIT_MODES.each do |mode|
        reader = fixture(name, mode: mode)

        2.times { refute_nil(reader.get('1.1.1.1'), "#{name} (#{mode})") }
        reader.close
      end
    end
  end

  def test_value_count_boundary
    # The at-limit fixture decodes to exactly 65,536 values under the flat rule
    # and must decode. One more value must be rejected. The pointer-heavy
    # fixture reaches 65,535 values through pointers, which cost nothing beyond
    # the values they resolve to, so it must decode too.
    assert_fixture_decodes('decoder-value-limit')
    assert_fixture_decodes('decoder-value-limit-pointer-heavy')
    assert_fixture_rejected(
      'decoder-value-limit-over',
      'The MaxMind DB file\'s data section exceeds the maximum number of values',
    )
  end

  def test_payload_amplification_is_bounded
    # Each record points many times at one large string or bytes value.
    # Following each pointer would copy the target again, so a reader that
    # materializes every occurrence produces far more data than the file holds.
    # The -worst-case fixture stays at exactly the value limit, so only the
    # payload byte budget stops it.
    message = 'The MaxMind DB file\'s data section exceeds the maximum number of bytes'

    assert_fixture_rejected('payload-amplification-dos', message)
    assert_fixture_rejected('payload-amplification-dos-string', message)
    assert_fixture_rejected('payload-amplification-dos-worst-case', message)
  end

  def test_payload_byte_budget_boundary
    # The at-limit fixture materializes exactly 2 MiB of payload and must
    # decode. The over-limit fixture holds one byte more and must be rejected,
    # so an off-by-one in the byte budget is caught.
    assert_fixture_decodes('decoder-payload-limit')
    assert_fixture_rejected(
      'decoder-payload-limit-over',
      'The MaxMind DB file\'s data section exceeds the maximum number of bytes',
    )
  end

  def test_metadata_payload_amplification_is_bounded
    # The languages metadata array points many times at one large string.
    # Opening the database decodes the metadata, so the same budget must reject
    # it there rather than materialize the amplified payload.
    LIMIT_MODES.each do |mode|
      assert_raises(MaxMind::DB::InvalidDatabaseError, mode.to_s) do
        fixture('metadata-payload-limit', mode: mode)
      end
    end
  end

  def test_limits_are_configurable
    # Raising a limit accepts a fixture that the default rejects, for records
    # and for metadata. Lowering the depth limit rejects an ordinary record. The
    # metadata nests three deep (a pointer inside the languages array), so a
    # depth of 3 still opens the database. The record nests deeper.
    assert_fixture_decodes('decoder-value-limit-over', max_values: 65_537)
    assert_fixture_decodes('decoder-payload-limit-over', max_payload_bytes: 1 << 22)
    reader = fixture('metadata-payload-limit', max_payload_bytes: 1 << 22)

    refute_nil(reader.metadata.languages)
    reader.close

    assert_fixture_rejected(
      'decoder',
      'The MaxMind DB file\'s data section exceeds the maximum depth',
      max_depth: 3,
    )
  end

  def test_invalid_limit_raises
    [0, -1, 1.5, '1', nil].each do |value|
      assert_raises(ArgumentError, value.inspect) do
        fixture('decoder', max_values: value)
      end
    end
  end

  def test_ip_validation
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    e = assert_raises ArgumentError do
      reader.get('not_ip')
    end
    assert_includes(e.message, 'invalid address')
    reader.close
  end

  def test_missing_database
    e = assert_raises SystemCallError do
      MaxMind::DB.new('file-does-not-exist.mmdb')
    end
    assert_includes(e.message, 'No such file or directory')
  end

  def test_nondatabase
    e = assert_raises MaxMind::DB::InvalidDatabaseError do
      MaxMind::DB.new('README.md')
    end
    assert_equal(
      'Metadata section not found. Is this a valid MaxMind DB file?',
      e.message,
    )
  end

  def test_short_nondatabase
    [
      '', "\xAB\xCD".b, "\xAB\xCD\xEFMaxMind.co".b,
      "\xAB\xCD\xEFMaxMind.co".b.force_encoding(Encoding::UTF_8)
    ].each do |buf|
      e = assert_raises(MaxMind::DB::InvalidDatabaseError, buf.inspect) do
        MaxMind::DB.new(buf, mode: MaxMind::DB::MODE_PARAM_IS_BUFFER)
      end
      assert_equal(
        'Metadata section not found. Is this a valid MaxMind DB file?',
        e.message,
      )
    end
  end

  def test_buffer_that_is_not_binary
    binary = File.binread('test/data/test-data/GeoIP2-City-Test.mmdb')
    expected = MaxMind::DB.new(binary, mode: MaxMind::DB::MODE_PARAM_IS_BUFFER)
    reader = MaxMind::DB.new(
      binary.dup.force_encoding(Encoding::UTF_8),
      mode: MaxMind::DB::MODE_PARAM_IS_BUFFER,
    )

    assert_equal(expected.metadata.node_count, reader.metadata.node_count)
    assert_equal(expected.get('81.2.69.160'), reader.get('81.2.69.160'))
    refute_nil(reader.get('81.2.69.160'))
  end

  def test_metadata_uses_the_last_marker
    marker = "\xAB\xCD\xEFMaxMind.com".b
    buf = marker + MMDBUtil.make_metadata_map(24) +
          marker + MMDBUtil.make_metadata_map(28)

    reader = MaxMind::DB.new(buf, mode: MaxMind::DB::MODE_PARAM_IS_BUFFER)

    assert_equal(28, reader.metadata.record_size)
  end

  def test_metadata_search_limit
    # The search covers the last 131,072 bytes of the database.
    marker = "\xAB\xCD\xEFMaxMind.com".b
    metadata = marker + MMDBUtil.make_metadata_map(24)
    padding = "\x00".b * (131_072 - metadata.bytesize)

    # The marker starts at the first byte of the search.
    buf = ("\x00".b * 100) + metadata + padding
    reader = MaxMind::DB.new(buf, mode: MaxMind::DB::MODE_PARAM_IS_BUFFER)

    assert_equal(24, reader.metadata.record_size)

    # The marker starts one byte before the search.
    buf = ("\x00".b * 100) + metadata + padding + "\x00".b
    assert_raises(MaxMind::DB::InvalidDatabaseError) do
      MaxMind::DB.new(buf, mode: MaxMind::DB::MODE_PARAM_IS_BUFFER)
    end
  end

  def test_too_many_constructor_args
    e = assert_raises ArgumentError do
      MaxMind::DB.new('README.md', {}, 'blah')
    end
    assert_includes(e.message, 'wrong number of arguments')
  end

  def test_no_constructor_args
    e = assert_raises ArgumentError do
      MaxMind::DB.new
    end
    assert_includes(e.message, 'wrong number of arguments')
  end

  def test_too_many_get_args
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    e = assert_raises ArgumentError do
      reader.get('1.1.1.1', 'blah')
    end
    assert_includes(e.message, 'wrong number of arguments')
    reader.close
  end

  def test_no_get_args
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    e = assert_raises ArgumentError do
      reader.get
    end
    assert_includes(e.message, 'wrong number of arguments')
    reader.close
  end

  def test_metadata_args
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    e = assert_raises ArgumentError do
      reader.metadata('hi')
    end
    assert_includes(e.message, 'wrong number of arguments')
    reader.close
  end

  def test_metadata_unknown_attribute
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    assert_raises NoMethodError do
      reader.metadata.what
    end
    reader.close
  end

  def test_close
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    reader.close
  end

  def test_double_close
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    reader.close
    reader.close
  end

  def test_closed_get
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    reader.close
    e = assert_raises IOError do
      reader.get('1.1.1.1')
    end
    assert_equal('closed stream', e.message)
  end

  def test_closed_metadata
    reader = MaxMind::DB.new(
      'test/data/test-data/MaxMind-DB-test-decoder.mmdb'
    )
    reader.close

    assert_equal(
      { 'en' => 'MaxMind DB Decoder Test database - contains every MaxMind DB data type' },
      reader.metadata.description,
    )
  end

  def test_threads
    reader = MaxMind::DB.new(
      'test/data/test-data/GeoIP2-Domain-Test.mmdb'
    )

    num_threads = 16
    num_lookups = 32
    thread_lookups = []
    num_threads.times do
      thread_lookups << []
    end

    threads = []
    num_threads.times do |i|
      # rubocop:disable ThreadSafety/NewThread
      threads << Thread.new do
        # rubocop:enable ThreadSafety/NewThread
        num_lookups.times do |j|
          thread_lookups[i] << reader.get("65.115.240.#{j}")
          thread_lookups[i] << reader.get("2a02:2770:3::#{j}")
        end
      end
    end

    threads.each(&:join)

    thread_lookups.each do |a|
      assert_equal(num_lookups * 2, a.length)
      thread_lookups.each do |b|
        assert_equal(a, b)
      end
    end

    reader.close
  end

  # In these tests I am trying to exercise Reader#read_node directly. It is not
  # too easy to test its behaviour with real databases, so construct dummy ones
  # directly.
  #
  def test_read_node
    tests = [
      {
        record_size: 24,
        # Left record + right record
        node_bytes: "\xab\xcd\xef".b + "\xbc\xfe\xfa".b,
        left: 11_259_375,
        right: 12_386_042,
        check_left: "\x00\xab\xcd\xef".b.unpack1('N'),
        check_right: "\x00\xbc\xfe\xfa".b.unpack1('N'),
      },
      {
        record_size: 28,
        # Left record (part) + middle byte + right record (part)
        node_bytes: "\xab\xcd\xef".b + "\x12".b + "\xfd\xdc\xfa".b,
        left: 28_036_591,
        right: 50_191_610,
        check_left: "\x01\xab\xcd\xef".b.unpack1('N'),
        check_right: "\x02\xfd\xdc\xfa".b.unpack1('N'),
      },
      {
        record_size: 32,
        # Left record + right record
        node_bytes: "\xab\xcd\xef\x12".b + "\xfd\xdc\xfa\x15".b,
        left: 2_882_400_018,
        right: 4_259_117_589,
        check_left: "\xab\xcd\xef\x12".b.unpack1('N'),
        check_right: "\xfd\xdc\xfa\x15".b.unpack1('N'),
      },
    ]

    tests.each do |test|
      buf = ''.b
      buf += test[:node_bytes]

      buf += "\x00".b * 16

      buf += "\xab\xcd\xefMaxMind.com".b
      buf += MMDBUtil.make_metadata_map(test[:record_size])

      reader = MaxMind::DB.new(
        buf, mode: MaxMind::DB::MODE_PARAM_IS_BUFFER
      )

      assert_equal(reader.metadata.record_size, test[:record_size])

      io = reader.instance_variable_get(:@io)

      assert_equal(test[:left],  reader.send(:read_node, io, 0, 0))
      assert_equal(test[:right], reader.send(:read_node, io, 0, 1))
      assert_equal(test[:left],  test[:check_left])
      assert_equal(test[:right], test[:check_right])
    end
  end

  def check_metadata(reader, ip_version, record_size)
    metadata = reader.metadata

    assert_equal(2, metadata.binary_format_major_version, 'major_version')
    assert_equal(0, metadata.binary_format_minor_version, 'minor_version')
    assert_operator(metadata.build_epoch, :>, 1_373_571_901, 'build_epoch')
    assert_equal('Test', metadata.database_type, 'database_type')
    assert_equal(
      {
        'en' => 'Test Database',
        'zh' => 'Test Database Chinese',
      },
      metadata.description,
      'description',
    )
    assert_equal(ip_version, metadata.ip_version, 'ip_version')
    assert_equal(%w[en zh], metadata.languages, 'languages')
    assert_operator(metadata.node_count, :>, 36, 'node_count')
    assert_equal(record_size, metadata.record_size, 'record_size')
  end

  def check_ipv4(reader, filename)
    6.times do |i|
      address = "1.1.1.#{2**i}"

      assert_equal(
        { 'ip' => address },
        reader.get(address),
        "found expected data record for #{address} in #{filename}",
      )
    end

    pairs = {
      '1.1.1.3' => '1.1.1.2',
      '1.1.1.5' => '1.1.1.4',
      '1.1.1.7' => '1.1.1.4',
      '1.1.1.9' => '1.1.1.8',
      '1.1.1.15' => '1.1.1.8',
      '1.1.1.17' => '1.1.1.16',
      '1.1.1.31' => '1.1.1.16',
    }
    pairs.each do |key_address, value_address|
      data = { 'ip' => value_address }

      assert_equal(
        data,
        reader.get(key_address),
        "found expected data record for #{key_address} in #{filename}",
      )
    end

    ['1.1.1.33', '255.254.253.123'].each do |ip|
      assert_nil(
        reader.get(ip),
        "#{ip} is not in #{filename}",
      )
    end
  end

  def check_ipv6(reader, filename)
    subnets = [
      '::1:ffff:ffff', '::2:0:0', '::2:0:40', '::2:0:50', '::2:0:58',
    ]

    subnets.each do |address|
      assert_equal(
        { 'ip' => address },
        reader.get(address),
        "found expected data record for #{address} in #{filename}",
      )
    end

    pairs = {
      '::2:0:1' => '::2:0:0',
      '::2:0:33' => '::2:0:0',
      '::2:0:39' => '::2:0:0',
      '::2:0:41' => '::2:0:40',
      '::2:0:49' => '::2:0:40',
      '::2:0:52' => '::2:0:50',
      '::2:0:57' => '::2:0:50',
      '::2:0:59' => '::2:0:58',
    }

    pairs.each do |key_address, value_address|
      assert_equal(
        { 'ip' => value_address },
        reader.get(key_address),
        "found expected data record for #{key_address} in #{filename}",
      )
    end

    ['1.1.1.33', '255.254.253.123', '89fa::'].each do |ip|
      assert_nil(
        reader.get(ip),
        "#{ip} is not in #{filename}",
      )
    end
  end
end
