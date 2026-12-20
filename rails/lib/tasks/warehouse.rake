# Compares the keys Rails exported with RAILS_DEMO. Reads Snowflake; writes nothing.
namespace :warehouse do
  desc "Print the differences between the keys Rails exported and RAILS_DEMO (reads only)"
  task reconcile: :environment do
    puts Warehouse::Reconcile.lines(Warehouse::Reconcile.new.run)
  end
end
