# frozen_string_literal: true

require 'maxmind/db/reader_helpers'

module MaxMind
  class DB
    # @!visibility private
    class MemoryReader
      include ReaderHelpers

      def initialize(filename, options = {})
        if options[:is_buffer]
          # Reads use byte offsets and must return binary Strings. Keep a
          # binary buffer itself, so the reader sees changes the caller makes.
          @buf = if filename.encoding == Encoding::BINARY
                   filename
                 else
                   filename.b
                 end
          @size = @buf.length
          return
        end

        @buf = File.read(filename, mode: 'rb').freeze
        @size = @buf.length
      end

      attr_reader :size

      # MemoryReader keeps no state for a lookup, so all lookups can share it.
      def for_lookup
        self
      end

      def close; end

      # Return the byte at +offset+ as an Integer without allocating a String.
      def getbyte(offset)
        @buf.getbyte(offset) || raise_bad_data
      end

      def read(offset, size)
        return ''.b if size == 0

        raise_bad_data if offset + size > @buf.length

        @buf.byteslice(offset, size)
      end
    end
  end
end
