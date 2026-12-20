using Xunit;
public class Checks {
    [Theory]
    [InlineData("one","a",true)]
    [InlineData("two","b",true)]
    [InlineData("","a",false)]
    [InlineData("one","x",false)]
    public void AcceptOnlyNamedVotersAndKnownChoices(string id,string choice,bool expected) {
        Assert.Equal(expected, Worker.Ballot.Valid(id,choice));
    }
}
