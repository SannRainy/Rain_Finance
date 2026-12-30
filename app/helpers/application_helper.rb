module ApplicationHelper
  def input_classes
    "mt-2 block w-full rounded-md border border-hairline bg-surface px-3.5 py-2.5 text-base text-ink " \
      "placeholder:text-muted/70 transition-[border-color,box-shadow] duration-150 ease-out " \
      "focus-visible:border-brand-600 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-600/25 " \
      "aria-[invalid=true]:border-status-overdue aria-[invalid=true]:focus-visible:ring-status-overdue/25 " \
      "disabled:cursor-not-allowed disabled:opacity-60 " \
      "dark:border-storm-hairline dark:bg-storm-canvas dark:text-storm-ink dark:placeholder:text-storm-muted/70 " \
      "dark:focus-visible:border-brand-400 dark:focus-visible:ring-brand-400/25"
  end

  def compact_input_classes
    "block w-full rounded-md border border-hairline bg-canvas px-3 py-2 text-base sm:text-sm text-ink " \
      "placeholder:text-muted/70 transition-[border-color,box-shadow] duration-150 ease-out " \
      "focus-visible:border-brand-600 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-600/25 " \
      "disabled:cursor-not-allowed disabled:opacity-60 " \
      "dark:border-storm-hairline dark:bg-storm-canvas dark:text-storm-ink dark:placeholder:text-storm-muted/70 " \
      "dark:focus-visible:border-brand-400 dark:focus-visible:ring-brand-400/25"
  end

  def label_classes
    "block text-sm font-medium text-ink dark:text-storm-ink"
  end

  def primary_button_classes(full_width: false, size: :md)
    width = full_width ? "w-full " : ""
    sizing = size == :sm ? "px-4 py-2 text-sm" : "px-5 py-3 text-base"
    "#{width}inline-flex cursor-pointer items-center justify-center rounded-md bg-brand-600 #{sizing} font-medium text-white " \
      "transition-[background-color,scale] duration-150 ease-out hover:bg-brand-700 " \
      "active:scale-[0.96] disabled:pointer-events-none disabled:opacity-60 " \
      "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-600 focus-visible:ring-offset-2 focus-visible:ring-offset-surface " \
      "dark:bg-brand-400 dark:text-storm-canvas dark:hover:bg-brand-300 " \
      "dark:focus-visible:ring-brand-400 dark:focus-visible:ring-offset-storm-surface"
  end

  def secondary_button_classes(full_width: false, size: :sm)
    width = full_width ? "w-full " : ""
    sizing = size == :md ? "px-4 py-3 text-base" : "px-3.5 py-2 text-sm"
    "#{width}inline-flex cursor-pointer items-center justify-center rounded-md border border-hairline bg-surface #{sizing} font-medium text-ink " \
      "transition-[background-color,border-color,scale] duration-150 ease-out hover:bg-canvas " \
      "active:scale-[0.96] disabled:pointer-events-none disabled:opacity-60 " \
      "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-600 " \
      "dark:border-storm-hairline dark:bg-storm-surface dark:text-storm-ink dark:hover:bg-storm-canvas " \
      "dark:focus-visible:ring-brand-400"
  end

  def danger_button_classes(size: :sm)
    sizing = size == :md ? "px-4 py-3 text-base" : "px-3.5 py-2 text-sm"
    "inline-flex cursor-pointer items-center justify-center rounded-md border border-status-overdue/30 bg-status-overdue-bg #{sizing} font-medium text-status-overdue " \
      "transition-[background-color,scale] duration-150 ease-out hover:bg-status-overdue/10 " \
      "active:scale-[0.96] disabled:pointer-events-none disabled:opacity-60 " \
      "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-status-overdue " \
      "dark:border-status-overdue-dark/30 dark:bg-status-overdue-dark-bg dark:text-status-overdue-dark"
  end

  def subtle_link_classes
    "rounded font-medium text-brand-600 underline-offset-4 transition-colors duration-150 hover:text-brand-700 hover:underline " \
      "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-600 " \
      "dark:text-brand-400 dark:hover:text-brand-300 dark:focus-visible:ring-brand-400"
  end
end
