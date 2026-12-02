# frozen_string_literal: true

require 'maxmind/db/errors'

module MaxMind
  class DB
    # Methods that FileReader and MemoryReader share.
    #
    # @!visibility private
    module ReaderHelpers
      # Override to not show the reader's buffer or windows in inspect, so
      # irb does not print them.
      def inspect
        "#<#{self.class.name}:0x#{object_id.to_s(16)}, @size=#{@size.inspect}>"
      end

      private

      def raise_bad_data
        raise InvalidDatabaseError, 'The MaxMind DB file contains bad data'
      end
    end
  end
end
