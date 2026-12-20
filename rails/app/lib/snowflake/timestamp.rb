module Snowflake
  # Parses a TIMESTAMP_NTZ value from the SQL API. Snowflake returns it as epoch seconds with nanoseconds,
  # for example "1793596440.000000000"; anything else is read as a date and time in UTC.
  module Timestamp
    module_function

    def parse(value)
      text = value.to_s
      return Time.at(Rational(text)).utc if text.match?(/\A\d+(\.\d+)?\z/)

      Time.zone.parse(text).utc
    end
  end
end
