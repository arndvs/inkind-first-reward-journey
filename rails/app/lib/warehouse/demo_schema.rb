module Warehouse
  # Runs sql/10_rails_demo_schema.sql through the SQL API, one statement per request. The SQL API takes one
  # statement at a time, so the file is split on semicolons after its -- comments are removed.
  module DemoSchema
    PATH = Rails.root.join("..", "sql", "10_rails_demo_schema.sql")

    module_function

    # USE is dropped: the SQL API rejects it, and the request already names the database and schema.
    # Comments and semicolons are read only outside quoted literals, so a literal keeps its own ';' and '--'.
    def statements(text = File.read(PATH))
      result = []
      current = +""
      quoted = false
      index = 0
      while index < text.length
        char = text[index]
        if !quoted && char == "-" && text[index + 1] == "-"
          index += 1 until index >= text.length || text[index] == "\n"
          next
        end
        quoted = !quoted if char == "'"
        if !quoted && char == ";"
          result << current
          current = +""
        else
          current << char
        end
        index += 1
      end
      result << current
      result.map(&:strip).reject { |statement| statement.empty? || statement.start_with?("USE ") }
    end
    def reset!(client:)
      statements.each { |statement| client.query(statement) }
    end
  end
end
