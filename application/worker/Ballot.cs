namespace Worker {
    public static class Ballot {
        public static bool Valid(string id, string vote) =>
            !string.IsNullOrWhiteSpace(id) && (vote == "a" || vote == "b");
    }
}
