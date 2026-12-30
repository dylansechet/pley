import { screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import type { ItemDetail } from "@/api/types";
import { makeItem } from "@/test/fixtures";
import { itemUrl } from "@/lib/urls";
import { LocationDisplay, mockApi, renderWithProviders } from "@/test/render";
import { EditDialogs, editActions } from "./EditMenu";

function movie(overrides: Partial<ItemDetail> = {}): ItemDetail {
  return {
    ...makeItem({ id: 5, kind: "movie", title: "Alien: Director's Cut", year: 1979 }),
    original_title: null,
    tagline: null,
    genres: [],
    studio: null,
    content_rating: null,
    tmdb_id: 348,
    imdb_id: null,
    files: [],
    in_watchlist: false,
    ...overrides,
  };
}

describe("EditDialogs", () => {
  it("says which fields come from the NFO file, and an edit's lock wins", () => {
    renderWithProviders(
      <EditDialogs item={movie({ nfo_fields: ["summary", "title"], locked_fields: ["title"] })} dialog="details" onClose={() => {}} />,
    );
    expect(screen.getByText(/Fields from the NFO file next to it win over the metadata source/)).toBeInTheDocument();
    // The title is edited: its lock shows; the summary is the NFO file's.
    expect(screen.getAllByText("From the NFO file")).toHaveLength(1);
    expect(screen.getByRole("button", { name: "Lock Title" })).toHaveAttribute("aria-pressed", "true");
    expect(screen.getByRole("button", { name: "Lock Summary" })).toHaveAttribute("aria-pressed", "false");
  });

  const saved = async (user: ReturnType<typeof userEvent.setup>, item: ItemDetail, change: () => Promise<void>) => {
    const requests = mockApi({ "PATCH /api/items/5": () => item });
    const { unmount } = renderWithProviders(<EditDialogs item={item} dialog="details" onClose={() => {}} />);
    await change();
    await user.click(screen.getByRole("button", { name: "Save" }));
    await waitFor(() => expect(requests.some((r) => r.method === "PATCH")).toBe(true));
    unmount();
    return requests.find((r) => r.method === "PATCH")?.body;
  };
  const lockOf = (field: string) => screen.getByRole("button", { name: `Lock ${field}` });

  it("edits a rating, shown to one decimal, and locks it", async () => {
    const user = userEvent.setup();
    const item = movie({ rating: 7.149 });
    const body = await saved(user, item, async () => {
      const rating = screen.getByLabelText("Rating");
      expect(rating).toHaveValue("7.1");
      expect(lockOf("Rating")).toHaveAttribute("aria-pressed", "false");
      await user.clear(rating);
      await user.type(rating, "8,5");
      expect(lockOf("Rating")).toHaveAttribute("aria-pressed", "true");
    });
    expect(body).toEqual({ rating: 8.5 });
    // As typed when it isn't a number: the server says what it takes.
    expect(await saved(user, item, () => user.type(screen.getByLabelText("Rating"), "x"))).toEqual({ rating: "7.1x" });
    // Emptied, it is kept empty.
    expect(await saved(user, item, () => user.clear(screen.getByLabelText("Rating")))).toEqual({ rating: "" });
  });

  it("leaves alone what a refresh changed while it was open", async () => {
    const user = userEvent.setup();
    const before = movie({ rating: 7.1, summary: "Old.", labels: [] });
    const after = { ...before, rating: 7.3, summary: "New.", labels: ["Coast"] };
    const requests = mockApi({ "PATCH /api/items/5": () => after });
    const { rerender } = renderWithProviders(<EditDialogs item={before} dialog="details" onClose={() => {}} />);
    rerender(<EditDialogs item={after} dialog="details" onClose={() => {}} />);
    expect(lockOf("Rating")).toHaveAttribute("aria-pressed", "false");
    await user.type(screen.getByLabelText("Tagline"), "Quiet.");
    await user.click(screen.getByRole("button", { name: "Save" }));
    await waitFor(() => expect(requests.some((r) => r.method === "PATCH")).toBe(true));
    expect(requests.find((r) => r.method === "PATCH")?.body).toEqual({ tagline: "Quiet." });
  });

  it("offers a rating for movies, shows and episodes only", () => {
    for (const [kind, rated] of [["show", true], ["episode", true], ["season", false], ["album", false]] as const) {
      const { unmount } = renderWithProviders(<EditDialogs item={movie({ kind })} dialog="details" onClose={() => {}} />);
      expect(screen.queryByLabelText("Rating") !== null, kind).toBe(rated);
      unmount();
    }
  });

  it("locks a field as it is, and drops an edit with its lock", async () => {
    const user = userEvent.setup();
    const body = await saved(user, movie({ rating: 7.149, tagline: "Quiet." }), async () => {
      await user.click(lockOf("Rating"));
      expect(lockOf("Rating")).toHaveAttribute("aria-pressed", "true");
      // Locked and unlocked again: nothing to do.
      await user.click(lockOf("Year"));
      await user.click(lockOf("Year"));
      await user.type(screen.getByLabelText("Tagline"), " Too quiet.");
      await user.click(lockOf("Tagline"));
      expect(screen.getByLabelText("Tagline")).toHaveValue("Quiet.");
      expect(lockOf("Tagline")).toHaveAttribute("aria-pressed", "false");
    });
    // By its name, not its rounded value.
    expect(body).toEqual({ lock: ["rating"] });
  });

  it("resets a field that is unlocked, or a title that is emptied", async () => {
    const user = userEvent.setup();
    const item = movie({ rating: 9, summary: "Mine.", locked_fields: ["rating", "summary", "title", "year"] });
    const body = await saved(user, item, async () => {
      await user.click(lockOf("Rating"));
      expect(screen.getByText("Goes back to its default when you save")).toBeInTheDocument();
      await user.clear(screen.getByLabelText("Title"));
      expect(lockOf("Title")).toHaveAttribute("aria-pressed", "false");
      // Changed one's mind, by the lock or by typing.
      await user.click(lockOf("Year"));
      await user.click(lockOf("Year"));
      await user.click(lockOf("Summary"));
      await user.type(screen.getByLabelText("Summary"), " Again.");
      expect(lockOf("Summary")).toHaveAttribute("aria-pressed", "true");
    });
    expect(body).toEqual({ title: null, rating: null, summary: "Mine. Again." });
  });

  it("resets every detail once it is confirmed", async () => {
    const user = userEvent.setup();
    let closed = 0;
    const requests = mockApi({ "DELETE /api/items/5/edits": () => movie({ locked_fields: ["poster"] }) });
    renderWithProviders(
      <EditDialogs item={movie({ locked_fields: ["poster", "rating"] })} dialog="details" onClose={() => closed++} />,
    );
    const deleted = () => requests.filter((r) => r.method === "DELETE").map((r) => r.path);
    await user.click(screen.getByRole("button", { name: "Reset to defaults" }));
    const confirm = screen.getByRole("dialog", { name: "Reset to defaults?" });
    await user.click(within(confirm).getByRole("button", { name: "Cancel" }));
    expect(screen.queryByRole("dialog", { name: "Reset to defaults?" })).not.toBeInTheDocument();
    expect(deleted()).toEqual([]);
    await user.click(screen.getByRole("button", { name: "Reset to defaults" }));
    await user.click(screen.getByRole("button", { name: "Reset" }));
    expect(await screen.findByText("Details reset to defaults")).toBeInTheDocument();
    expect([deleted(), closed]).toEqual([["/api/items/5/edits"], 1]);
  });

  it("has nothing to reset where only pictures and the match are kept", () => {
    renderWithProviders(<EditDialogs item={movie({ locked_fields: ["match", "poster"] })} dialog="details" onClose={() => {}} />);
    expect(screen.getByRole("button", { name: "Reset to defaults" })).toBeDisabled();
  });

  it("replaces the labels, suggesting those titles carry", async () => {
    const user = userEvent.setup();
    const requests = mockApi({
      "GET /api/labels": () => [{ label: "Kometa", items: 12, rules: 0 }],
      "PATCH /api/items/5": () => movie({ labels: ["Override: Kids"] }),
    });
    renderWithProviders(<EditDialogs item={movie({ labels: ["Kometa", "4K"] })} dialog="details" onClose={() => {}} />);
    await user.click(screen.getByRole("button", { name: "Remove 4K" }));
    await user.type(screen.getByLabelText("Labels"), "Override: Kids{Enter}");
    await user.click(screen.getByRole("button", { name: "Save" }));
    await waitFor(() =>
      expect(requests.find((r) => r.method === "PATCH")?.body).toEqual({ labels: ["Kometa", "Override: Kids"] }),
    );
  });

  it("splits genres at commas, and at the 、 and ， Chinese and Japanese list with", async () => {
    const user = userEvent.setup();
    const requests = mockApi({ "PATCH /api/items/5": () => movie() });
    renderWithProviders(<EditDialogs item={movie()} dialog="details" onClose={() => {}} />);
    await user.type(screen.getByLabelText("Genres"), "Drama, Thriller、ドラマ，スリラー");
    await user.click(screen.getByRole("button", { name: "Save" }));
    await waitFor(() =>
      expect(requests.find((r) => r.method === "PATCH")?.body).toEqual({
        genres: ["Drama", "Thriller", "ドラマ", "スリラー"],
      }),
    );
  });

  it("suggests labels profiles' exceptions name before any title carries them", async () => {
    const user = userEvent.setup();
    mockApi({ "GET /api/labels": () => [{ label: "Kids OK", items: 0, rules: 2 }] });
    renderWithProviders(<EditDialogs item={movie({ labels: [] })} dialog="details" onClose={() => {}} />);
    await user.type(screen.getByLabelText("Labels"), "kid");
    const option = await screen.findByRole("option", { name: /Kids OK/ });
    expect(option).toHaveTextContent("In exceptions");
  });

  it("says which country's ratings a rating is read with", async () => {
    const user = userEvent.setup();
    renderWithProviders(
      <EditDialogs
        item={movie({ content_rating: "A", content_rating_country: "IN", nfo_fields: ["content_rating"] })}
        dialog="details"
        onClose={() => {}}
      />,
    );
    expect(screen.getByText("Country: India")).toBeInTheDocument();
    // Typed by hand, it has no country.
    await user.clear(screen.getByLabelText("Content rating"));
    await user.type(screen.getByLabelText("Content rating"), "PG");
    expect(screen.queryByText("Country: India")).not.toBeInTheDocument();
    expect(screen.getByText("Read with the ratings of the server’s country, set in Settings › Server")).toBeInTheDocument();
  });

  it("reads a rating as the server does: its written country's, else the region's or common ones", async () => {
    const user = userEvent.setup();
    const country = (code: string) => ({ country: code, name: code, ratings: [] });
    mockApi({ "GET /api/ratings/systems": () => ({ region: "PL", systems: [country("GB"), country("US")] }) });
    renderWithProviders(
      <EditDialogs item={movie({ content_rating: "B", content_rating_country: "IN" })} dialog="details" onClose={() => {}} />,
    );
    const field = screen.getByLabelText("Content rating");
    // Written with its country, it's that country's, whatever the item's.
    await user.clear(field);
    await user.type(field, "gb:15");
    expect(await screen.findByText("Country: United Kingdom")).toBeInTheDocument();
    await user.clear(field);
    await user.type(field, "USA/R");
    expect(screen.getByText("Country: United States")).toBeInTheDocument();
    // Poland has no ratings here: the US's and common names are read.
    await user.clear(field);
    await user.type(field, "PG");
    expect(
      screen.getByText("Read by the US’s ratings and others in common use: the server’s country has none here"),
    ).toBeInTheDocument();
    // "M/12" is a rating, Portugal's, not a country's.
    await user.clear(field);
    await user.type(field, "M/12");
    expect(screen.queryByText(/^Country:/)).not.toBeInTheDocument();
  });

  it("has no labels field where the server gave none", () => {
    renderWithProviders(<EditDialogs item={movie()} dialog="details" onClose={() => {}} />);
    expect(screen.queryByLabelText("Labels")).not.toBeInTheDocument();
  });

  it("says nothing of NFO files for an item without one", () => {
    renderWithProviders(<EditDialogs item={movie()} dialog="details" onClose={() => {}} />);
    expect(screen.queryByText("From the NFO file")).not.toBeInTheDocument();
    expect(screen.queryByText(/NFO file/)).not.toBeInTheDocument();
  });

  it("undoes Fix Match, for the NFO file to decide the match again", async () => {
    const user = userEvent.setup();
    const requests = mockApi({
      "GET /api/items/5/matches": () => [],
      "PATCH /api/items/5": () => movie({ locked_fields: [], tmdb_id: 8077, title: "Alien³" }),
    });
    renderWithProviders(<EditDialogs item={movie({ locked_fields: ["match"] })} dialog="match" onClose={() => {}} />);
    expect(screen.getByText(/Matched here by hand/)).toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: "Undo Fix Match" }));
    await waitFor(() => expect(requests.find((r) => r.method === "PATCH")?.body).toEqual({ match: null }));
    expect(await screen.findByText("Fix Match undone")).toBeInTheDocument();
  });

  it("goes to the movie a copy went into when Fix Match matched it to that one's title", async () => {
    const user = userEvent.setup();
    mockApi({
      "GET /api/items/5/matches": () => [
        { tmdb_id: 679, title: "Aliens", original_title: null, year: 1986, overview: null, poster_url: null },
      ],
      "POST /api/items/5/match": () => movie({ id: 9, tmdb_id: 679, title: "Aliens" }),
    });
    renderWithProviders(
      <>
        <EditDialogs item={movie()} dialog="match" onClose={() => {}} />
        <LocationDisplay />
      </>,
      { route: itemUrl(5) },
    );

    await user.click(await screen.findByRole("button", { name: /Aliens/ }));
    await waitFor(() => expect(screen.getByTestId("location")).toHaveTextContent(itemUrl(9)));
  });

  it("offers no undo for a match nobody fixed", () => {
    mockApi({ "GET /api/items/5/matches": () => [] });
    renderWithProviders(<EditDialogs item={movie()} dialog="match" onClose={() => {}} />);
    expect(screen.queryByRole("button", { name: "Undo Fix Match" })).not.toBeInTheDocument();
  });
});

function audiobook(overrides: Partial<ItemDetail> = {}): ItemDetail {
  return movie({
    ...makeItem({ id: 7, kind: "audiobook", title: "Small Hours", year: 1987 }),
    tmdb_id: null,
    book: { authors: ["Vale, Imogen"], narrators: [], series: null, series_index: null, openlibrary_id: "OL3W" },
    ...overrides,
  });
}

describe("editing an audiobook", () => {
  it("offers its details, its match and its cover, not a background", () => {
    expect(editActions(audiobook()).map((a) => [a.dialog, a.label])).toEqual([
      ["details", "Edit details…"],
      ["match", "Fix match…"],
      ["poster", "Choose cover…"],
    ]);
  });

  it("edits who wrote and reads a book and its series, a name to a line", async () => {
    const user = userEvent.setup();
    const requests = mockApi({ "PATCH /api/items/7": () => audiobook() });
    renderWithProviders(<EditDialogs item={audiobook()} dialog="details" onClose={() => {}} />);
    // A film's fields aren't a book's.
    expect(screen.queryByLabelText("Studio")).not.toBeInTheDocument();
    expect(screen.queryByLabelText("Content rating")).not.toBeInTheDocument();
    expect(screen.getByLabelText("Authors")).toHaveValue("Vale, Imogen");

    await user.type(screen.getByLabelText("Narrators"), "June Ashby{Enter}Ada Quill");
    await user.type(screen.getByLabelText("Series"), "Night Porters");
    await user.type(screen.getByLabelText("Book in series"), "2.5");
    await user.click(screen.getByRole("button", { name: "Save" }));
    await waitFor(() =>
      expect(requests.find((r) => r.method === "PATCH")?.body).toEqual({
        narrators: ["June Ashby", "Ada Quill"],
        series: "Night Porters",
        series_index: 2.5,
      }),
    );
  });

  it("matches a book to an Open Library work or a recording, marking the one it has", async () => {
    const user = userEvent.setup();
    const work = { asin: null, narrators: [], year: 1987, poster_url: null };
    const requests = mockApi({
      "GET /api/items/7/matches": () => [
        { ...work, openlibrary_id: "OL3W", title: "Small Hours", authors: ["Imogen Vale"] },
        { ...work, openlibrary_id: "OL9W", title: "Small Hours: A Porter's Year", authors: ["Imogen Vale"] },
        {
          openlibrary_id: null,
          asin: "B0HOURS001",
          title: "Small Hours (Unabridged)",
          authors: ["Imogen Vale"],
          narrators: ["June Ashby"],
          year: 2019,
          poster_url: null,
        },
      ],
      "POST /api/items/7/match": () => audiobook({ locked_fields: ["match"] }),
    });
    renderWithProviders(<EditDialogs item={audiobook()} dialog="match" onClose={() => {}} />);

    // Searched with the book's own writer.
    await screen.findByText("Open Library · OL9W");
    expect(requests.find((r) => r.path.startsWith("/api/items/7/matches"))?.path).toContain("author=Vale%2C+Imogen");
    expect(screen.getByRole("button", { name: /OL3W/ })).toHaveTextContent("Current");
    expect(screen.getByText("Read by June Ashby")).toBeInTheDocument();

    // Cleared, the author is asked for as none, not left out.
    await user.clear(screen.getByLabelText("Author"));
    await user.click(screen.getByRole("button", { name: "Search" }));
    await waitFor(() => expect(requests.at(-1)?.path).toMatch(/author=$/));

    await user.click(await screen.findByRole("button", { name: /B0HOURS001/ }));
    await waitFor(() =>
      expect(requests.find((r) => r.method === "POST")?.body).toEqual({ asin: "B0HOURS001" }),
    );
  });

  it("says a book's match was chosen by hand, and undoes it", async () => {
    const user = userEvent.setup();
    const requests = mockApi({
      "GET /api/items/7/matches": () => [],
      "PATCH /api/items/7": () => audiobook(),
    });
    renderWithProviders(<EditDialogs item={audiobook({ locked_fields: ["match"] })} dialog="match" onClose={() => {}} />);
    expect(screen.getByText(/the book’s files don’t change this match/)).toBeInTheDocument();
    await user.click(screen.getByRole("button", { name: "Undo Fix Match" }));
    await waitFor(() => expect(requests.find((r) => r.method === "PATCH")?.body).toEqual({ match: null }));
  });
});

describe("a movie's default version", () => {
  const version = (id: number, edition: string | null, height: number) => ({
    id,
    path: `Alien (1979) ${id}.mkv`,
    size: 0,
    container: null,
    duration_ms: null,
    bitrate: null,
    width: null,
    height,
    video_codec: null,
    audio_codec: null,
    streams: [],
    edition,
    selected_audio: null,
    selected_subtitle: null,
    chapters: [],
  });
  const theatrical = version(7, null, 1080);
  const directors = version(8, "Director's Cut", 1080);
  const files = [theatrical, directors];

  it("is offered for a movie with several versions only", () => {
    expect(editActions(movie({ files })).map((a) => a.dialog)).toContain("version");
    expect(editActions(movie({ files: [theatrical] })).map((a) => a.dialog)).not.toContain("version");
  });

  it("is chosen among them, and Automatic leaves it to each device", async () => {
    const user = userEvent.setup();
    const requests = mockApi({ "PUT /api/items/5/default-version": () => undefined, "GET /api/items/5": () => movie({ files }) });
    const { unmount } = renderWithProviders(<EditDialogs item={movie({ files })} dialog="version" onClose={() => {}} />);
    expect(screen.getByRole("radio", { name: /Automatic/ })).toBeChecked();
    await user.click(screen.getByRole("radio", { name: /Director's Cut/ }));
    await user.click(screen.getByRole("button", { name: "Save" }));
    await waitFor(() => expect(requests.find((r) => r.method === "PUT")?.body).toEqual({ file_id: 8 }));
    unmount();

    const again = mockApi({ "PUT /api/items/5/default-version": () => undefined, "GET /api/items/5": () => movie({ files }) });
    renderWithProviders(<EditDialogs item={movie({ files: [directors, theatrical], default_file_id: 8 })} dialog="version" onClose={() => {}} />);
    expect(screen.getByRole("radio", { name: /Director's Cut/ })).toBeChecked();
    await user.click(screen.getByRole("radio", { name: /Automatic/ }));
    await user.click(screen.getByRole("button", { name: "Save" }));
    await waitFor(() => expect(again.find((r) => r.method === "PUT")?.body).toEqual({ file_id: null }));
  });
});

describe("versions' editions", () => {
  const version = (id: number, height: number, edition: string | null, parsed: string | null, edited: boolean) => ({
    id,
    path: `/movies/Alien (1979)/Alien (1979) ${id}.mkv`,
    size: 0,
    container: null,
    duration_ms: null,
    bitrate: null,
    width: null,
    height,
    video_codec: null,
    audio_codec: null,
    streams: [],
    edition,
    parsed_edition: parsed,
    edition_edited: edited,
    selected_audio: null,
    selected_subtitle: null,
    chapters: [],
  });
  // Its name gives none; its name gives the Director's Cut; set by hand in place of its name's Extended.
  const files = [version(7, 2160, null, null, false), version(8, 1080, "Director's Cut", "Director's Cut", false), version(9, 720, "Theatrical", "Extended", true)];

  it("are offered for a movie's and an episode's versions", () => {
    expect(editActions(movie({ files: files.slice(0, 1) })).map((a) => a.dialog)).toContain("editions");
    expect(editActions({ ...movie({ files }), kind: "episode" }).map((a) => a.dialog)).toContain("editions");
    expect(editActions(movie()).map((a) => a.dialog)).not.toContain("editions");
    expect(editActions({ ...movie({ files }), kind: "track" }).map((a) => a.dialog)).not.toContain("editions");
  });

  it("save only the versions changed: typed, set to none, or given back to the file's name", async () => {
    const user = userEvent.setup();
    const requests = mockApi({
      "PUT /api/items/5/files/7/edition": () => undefined,
      "PUT /api/items/5/files/8/edition": () => undefined,
      "PUT /api/items/5/files/9/edition": () => undefined,
      "GET /api/items/5": () => movie({ files }),
    });
    renderWithProviders(<EditDialogs item={movie({ files })} dialog="editions" onClose={() => {}} />);
    const [none, directors, theatrical] = screen.getAllByRole("combobox") as [HTMLElement, HTMLElement, HTMLElement];
    // What applies while a field is empty.
    expect(none).toHaveAttribute("placeholder", "No edition");
    expect(directors).toHaveAttribute("placeholder", "Director's Cut");
    expect(theatrical).toHaveValue("Theatrical");
    // The versions' editions, and their names', are offered.
    const offered = [...document.querySelectorAll("#edition-suggestions option")].map((o) => o.getAttribute("value"));
    expect(offered).toEqual(["Director's Cut", "Theatrical", "Extended"]);

    await user.type(none, "Final Cut");
    await user.click(within(directors.parentElement!).getByRole("button", { name: "No edition" }));
    await user.click(within(theatrical.parentElement!).getByRole("button", { name: "Use the file's name" }));
    expect(theatrical).toHaveValue("");
    await user.click(screen.getByRole("button", { name: "Save" }));
    await waitFor(() => expect(requests.filter((r) => r.method === "PUT")).toHaveLength(3));
    const sent = Object.fromEntries(requests.filter((r) => r.method === "PUT").map((r) => [r.path, r.body]));
    expect(sent).toEqual({
      "/api/items/5/files/7/edition": { edition: "Final Cut" },
      "/api/items/5/files/8/edition": { edition: "" },
      "/api/items/5/files/9/edition": { edition: null },
    });
  });

  it("send nothing when nothing changed", async () => {
    const user = userEvent.setup();
    const requests = mockApi({ "GET /api/items/5": () => movie({ files }) });
    let closed = false;
    renderWithProviders(<EditDialogs item={movie({ files })} dialog="editions" onClose={() => (closed = true)} />);
    const [, , theatrical] = screen.getAllByRole("combobox") as [HTMLElement, HTMLElement, HTMLElement];
    // Typed again as it was.
    await user.clear(theatrical);
    await user.type(theatrical, "Theatrical ");
    await user.click(screen.getByRole("button", { name: "Save" }));
    expect(closed).toBe(true);
    expect(requests.filter((r) => r.method === "PUT")).toHaveLength(0);
  });
});
