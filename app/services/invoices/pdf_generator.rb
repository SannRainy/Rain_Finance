require "prawn"
require "prawn/table"

module Invoices
  class PdfGenerator
    def self.call(invoice)
      new(invoice).call
    end

    def initialize(invoice)
      @invoice = invoice
      @account = invoice.account
      @client = invoice.client
    end

    def call
      pdf = Prawn::Document.new(page_size: "A4", margin: 48)
      pdf.font "Helvetica"

      render_header(pdf)
      render_parties(pdf)
      render_items_table(pdf)
      render_totals(pdf)
      render_notes(pdf)

      pdf.render
    end

    private
      def render_header(pdf)
        pdf.bounding_box([ 0, pdf.cursor ], width: pdf.bounds.width) do
          pdf.text @account.name, size: 18, style: :bold, color: "14212B"
          pdf.text "Tax ID: #{@account.tax_id}", size: 9, color: "5B6B79" if @account.tax_id.present?

          pdf.move_up 22
          pdf.text "INVOICE", size: 20, style: :bold, align: :right, color: "0F6E7A"
          pdf.text @invoice.display_number, size: 11, align: :right, color: "14212B"
        end

        pdf.move_down 14
        pdf.stroke_color "D8E0E6"
        pdf.stroke_horizontal_rule
        pdf.move_down 18
      end

      def render_parties(pdf)
        top_y = pdf.cursor

        pdf.bounding_box([ 0, top_y ], width: 260) do
          pdf.text "Bill to", size: 9, style: :bold, color: "5B6B79"
          pdf.move_down 4
          pdf.text @client.name, size: 11, style: :bold, color: "14212B"
          pdf.text @client.email, size: 9, color: "5B6B79" if @client.email.present?
          pdf.text @client.phone, size: 9, color: "5B6B79" if @client.phone.present?
          pdf.text @client.billing_address, size: 9, color: "5B6B79" if @client.billing_address.present?
        end

        left_end_y = pdf.cursor

        pdf.bounding_box([ 300, top_y ], width: pdf.bounds.width - 300) do
          metadata = [
            [ "Status", @invoice.status.tr("_", " ").capitalize ],
            [ "Issue date", @invoice.issue_date&.to_s || "-" ],
            [ "Due date", @invoice.due_date&.to_s || "-" ],
            [ "Currency", @invoice.currency ]
          ]

          pdf.table(metadata, width: pdf.bounds.width, cell_style: { borders: [], padding: [ 2, 0 ], size: 9 }) do |table|
            table.column(0).text_color = "5B6B79"
            table.column(1).align = :right
            table.column(1).font_style = :bold
            table.column(1).text_color = "14212B"
          end
        end

        pdf.move_cursor_to([ left_end_y, pdf.cursor ].min - 24)
      end

      def render_items_table(pdf)
        rows = [ [ "Description", "Qty", "Unit price", "Amount" ] ]

        @invoice.invoice_items.each do |item|
          rows << [
            item.description,
            format_quantity(item.quantity),
            format_money(item.unit_price),
            format_money(item.line_total)
          ]
        end

        pdf.table(rows, header: true, width: pdf.bounds.width, cell_style: { size: 9, padding: [ 8, 8 ], border_color: "D8E0E6" }) do |table|
          table.row(0).font_style = :bold
          table.row(0).background_color = "F6F8FA"
          table.row(0).text_color = "14212B"
          table.column(1..3).align = :right
          table.column(0).width = pdf.bounds.width * 0.46
        end

        pdf.move_down 16
      end

      def render_totals(pdf)
        rows = [
          [ "Subtotal", format_money(@invoice.subtotal_amount) ]
        ]

        if @invoice.discount_amount.positive?
          rows << [ "Discount", "-#{format_money(@invoice.discount_amount)}" ]
        end

        if @invoice.tax_rate_bps.positive?
          rows << [ "Tax (#{@invoice.tax_rate_percent}%)", format_money(@invoice.tax_amount) ]
        end

        rows << [ "Total", format_money(@invoice.total_amount) ]

        if @invoice.paid_amount.positive?
          rows << [ "Paid", format_money(@invoice.paid_amount) ]
          rows << [ "Balance due", format_money(@invoice.remaining_amount) ]
        end

        pdf.bounding_box([ pdf.bounds.width - 230, pdf.cursor ], width: 230) do
          pdf.table(rows, width: 230, cell_style: { borders: [ :bottom ], border_color: "D8E0E6", padding: [ 6, 4 ], size: 9 }) do |table|
            table.column(0).text_color = "5B6B79"
            table.column(1).align = :right
            table.column(1).text_color = "14212B"

            total_index = rows.index { |label, _| label == "Total" }
            if total_index
              table.row(total_index).font_style = :bold
              table.row(total_index).size = 11
              table.row(total_index).text_color = "14212B"
            end
          end
        end

        pdf.move_down 24
      end

      def render_notes(pdf)
        return if @invoice.notes.blank?

        pdf.text "Notes", size: 9, style: :bold, color: "5B6B79"
        pdf.move_down 4
        pdf.text @invoice.notes, size: 9, color: "14212B"
      end

      def format_money(amount)
        integer_amount = amount.to_i
        formatted = integer_amount.abs.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse
        prefix = @invoice.currency == "IDR" ? "Rp" : @invoice.currency
        sign = integer_amount.negative? ? "-" : ""
        "#{sign}#{prefix} #{formatted}"
      end

      def format_quantity(quantity)
        BigDecimal(quantity.to_s).to_s("F").sub(/\.0+\z/, "")
      end
  end
end
