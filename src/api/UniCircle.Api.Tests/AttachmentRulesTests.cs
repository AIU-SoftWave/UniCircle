using UniCircle.Api.Attachments;
using Xunit;

namespace UniCircle.Api.Tests;

public class AttachmentRulesTests
{
    [Theory]
    [InlineData("poster", "image/png", true)]
    [InlineData("poster", "image/jpeg", true)]
    [InlineData("poster", "application/pdf", false)]
    [InlineData("rulebook", "application/pdf", true)]
    [InlineData("rulebook", "image/png", false)]
    [InlineData("cv", "application/pdf", true)]
    [InlineData("cv", "application/pdf; charset=utf-8", false)]
    public void Content_type_allowlist_matches_srs(string kind, string contentType, bool allowed)
    {
        Assert.Equal(allowed, AttachmentRules.IsAllowedContentType(kind, AttachmentRules.NormalizeContentType(contentType)));
    }

    [Fact]
    public void Size_limits_and_url_lifetimes_match_srs()
    {
        Assert.Equal(5L * 1024 * 1024, AttachmentRules.MaxBytesFor("poster"));
        Assert.Equal(10L * 1024 * 1024, AttachmentRules.MaxBytesFor("rulebook"));
        Assert.Equal(10L * 1024 * 1024, AttachmentRules.MaxBytesFor("cv"));
        Assert.Equal(TimeSpan.FromMinutes(5), AttachmentRules.UploadUrlLifetime);
        Assert.Equal(TimeSpan.FromMinutes(15), AttachmentRules.DownloadUrlLifetime);
    }

    [Fact]
    public void Object_keys_follow_srs_layout()
    {
        var activity = Guid.Parse("11111111-1111-4111-8111-111111111111");
        var user = Guid.Parse("22222222-2222-4222-8222-222222222222");

        Assert.Equal($"activities/{activity:D}/posters/poster", AttachmentRules.PosterKey(activity));
        Assert.Equal($"activities/{activity:D}/rulebooks/rulebook.pdf", AttachmentRules.RulebookKey(activity));
        var cvKey = AttachmentRules.CvKey(user);
        Assert.StartsWith($"users/{user:D}/cvs/", cvKey);
        Assert.EndsWith(".pdf", cvKey);
        Assert.NotEqual(cvKey, AttachmentRules.CvKey(user));
    }

    [Fact]
    public void Upload_request_validation_reports_missing_and_bad_fields()
    {
        Assert.NotEmpty(AttachmentRules.ValidateActivityUpload(null));
        var errors = AttachmentRules.ValidateActivityUpload(
            new ActivityUploadUrlRequest("banner", "", 0, new string('x', 256)));
        Assert.Contains(errors, e => e.Field == "kind");
        Assert.Contains(errors, e => e.Field == "content_type");
        Assert.Contains(errors, e => e.Field == "size_bytes");
        Assert.Contains(errors, e => e.Field == "file_name");

        Assert.NotEmpty(AttachmentRules.ValidateCvUpload(null));
        var cvErrors = AttachmentRules.ValidateCvUpload(
            new CvUploadUrlRequest("", null, Guid.Empty, null));
        Assert.Contains(cvErrors, e => e.Field == "content_type");
        Assert.Contains(cvErrors, e => e.Field == "size_bytes");
        Assert.Contains(cvErrors, e => e.Field == "registration_id");
    }
}
