module ApplicationHelper
  def input_classes
    "mt-2 block w-full rounded-md border border-hairline bg-surface px-3.5 py-2.5 text-base text-ink " \
      "placeholder:text-muted/70 transition-colors focus-visible:border-brand-600 focus-visible:outline-none " \
      "focus-visible:ring-2 focus-visible:ring-brand-600/20 disabled:cursor-not-allowed disabled:opacity-60 " \
      "dark:border-storm-hairline dark:bg-storm-canvas dark:text-storm-ink dark:placeholder:text-storm-muted/70 " \
      "dark:focus-visible:border-brand-400 dark:focus-visible:ring-brand-400/25"
  end

  def label_classes
    "block text-sm font-medium text-ink dark:text-storm-ink"
  end

  def primary_button_classes(full_width: false)
    width = full_width ? "w-full " : ""
    "#{width}cursor-pointer rounded-md bg-brand-600 px-5 py-3 text-base font-medium text-white " \
      "transition-colors hover:bg-brand-700 active:bg-brand-700/95 focus-visible:outline-none " \
      "focus-visible:ring-2 focus-visible:ring-brand-600 focus-visible:ring-offset-2 " \
      "focus-visible:ring-offset-surface disabled:cursor-not-allowed disabled:opacity-60 " \
      "dark:bg-brand-400 dark:text-storm-canvas dark:hover:bg-brand-300 " \
      "dark:focus-visible:ring-brand-400 dark:focus-visible:ring-offset-storm-surface"
  end

  def subtle_link_classes
    "rounded font-medium text-brand-600 transition-colors hover:text-brand-700 hover:underline " \
      "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-600 " \
      "dark:text-brand-400 dark:hover:text-brand-300 dark:focus-visible:ring-brand-400"
  end
end
